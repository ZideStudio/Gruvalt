"""Mixage et export du trailer par ffmpeg : la chaîne de mix.master (écho sur le lead, réverbération par convolution
de mix.impulse), pistes passées en flottants 32 bits (aucune perte avant la fin), puis volume réglé pour TARGET LUFS
et limiteur ; WAV 48 kHz 24 bits (le format des montages vidéo) et MP3 320 kbits/s.
"""

import array
import json
import math
import pathlib
import subprocess
import tempfile

import mix
from dsp import RATE, peak

ORDER = ("drums", "bass", "sub", "music", "strings", "brass", "lead", "fx")
SEND = {"music": 0.6, "strings": 0.8, "brass": 0.5, "lead": 0.45, "fx": 0.7}  # envoi vers la réverbération
EQ = "highpass=f=25:p=2,bass=g=3:f=100"  # sans l'infra-grave inutile (il mange la marge), graves rehaussés
TARGET = -14.0  # sonie intégrée visée (LUFS), celle des plateformes vidéo
CEILING = 0.79  # crête du limiteur final (-2 dBFS) : sous -1 dBTP, même rééchantillonné et en MP3
STEM_PEAK = 0.89  # crête de la plus forte des pistes séparées (-1 dBFS), toutes baissées d'autant
OUT_RATE = 48000


def ffmpeg(*args) -> str:
	r = subprocess.run(["ffmpeg", "-y", "-hide_banner", "-nostats", *map(str, args)], capture_output=True, text=True)
	if r.returncode:
		raise RuntimeError(r.stderr[-2000:])
	return r.stderr


def loudness(path) -> dict:
	"""Mesure EBU R128 (sonie intégrée input_i, crête vraie input_tp…) par le filtre loudnorm."""
	err = ffmpeg("-i", path, "-af", "loudnorm=print_format=json", "-f", "null", "-")
	return json.loads(err[err.rindex("{"):err.rindex("}") + 1])


def raw(path, chans) -> list:
	"""Piste stéréo en flottants 32 bits entrelacés, sans en-tête ; les arguments ffmpeg qui la lisent."""
	n = len(chans[0])
	data = array.array("f", bytes(8 * n))
	data[0::2] = array.array("f", chans[0])
	data[1::2] = array.array("f", chans[1])
	with open(path, "wb") as f:
		data.tofile(f)
	return ["-f", "f32le", "-ar", RATE, "-ac", 2, "-i", path]


def graph(delay: float) -> str:
	ins = {k: f"[{i}:a]" for i, k in enumerate(ORDER)}
	d = int(delay * 1000.0)
	sent = list(SEND)
	parts = [f"{ins['lead']}aecho=1.0:1.0:{d}|{2 * d}:0.3|0.16[lead]"]
	for k in sent:
		src = "[lead]" if k == "lead" else ins[k]
		parts.append(f"{src}asplit=2[{k}_dry][{k}_send]")
	weights = " ".join(str(SEND[k]) for k in sent)
	parts.append("".join(f"[{k}_send]" for k in sent) + f"amix=inputs={len(sent)}:normalize=0:weights={weights}[send]")
	parts.append(f"[send][{len(ORDER)}:a]afir=dry=0:wet=1[verb]")
	dry = "".join(f"[{k}_dry]" if k in SEND else ins[k] for k in ORDER)
	parts.append(f"{dry}[verb]amix=inputs={len(ORDER) + 1}:normalize=0:weights={'1 ' * len(ORDER)}0.45[out]")
	return ";".join(parts)


def master(stems: dict, delay: float, wav: pathlib.Path, mp3: pathlib.Path, stems_dir=None) -> dict:
	with tempfile.TemporaryDirectory() as tmp:
		tmp = pathlib.Path(tmp)
		inputs = {k: raw(tmp / f"{k}.raw", stems[k]) for k in ORDER}
		ir = tmp / "ir.wav"
		mix.impulse(str(ir))
		pre = tmp / "mix.wav"
		args = [a for k in ORDER for a in inputs[k]] + ["-i", ir]
		ffmpeg(*args, "-filter_complex", graph(delay), "-map", "[out]", "-c:a", "pcm_f32le", pre)
		gain = TARGET - float(loudness(pre)["input_i"])
		for _ in range(3):  # le limiteur rogne un peu de sonie : on corrige
			chain = f"{EQ},volume={gain:.2f}dB,alimiter=limit={CEILING}:level=0:attack=3:release=80,aresample={OUT_RATE}"
			ffmpeg("-i", pre, "-af", chain, "-map_metadata", -1, "-c:a", "pcm_s24le", "-ar", OUT_RATE, wav)
			got = loudness(wav)
			miss = TARGET - float(got["input_i"])
			if abs(miss) < 0.3:
				break
			gain += miss
		ffmpeg("-i", wav, "-map_metadata", -1, "-c:a", "libmp3lame", "-b:a", "320k", mp3)
		err = ffmpeg("-i", pre, "-af", f"{EQ},volume={gain:.2f}dB,volumedetect", "-f", "null", "-")
		got["limiter"] = float(err.split("max_volume:")[1].split()[0]) - 20.0 * math.log10(CEILING)  # dB rognés au plus fort
		if stems_dir:
			stems_dir.mkdir(parents=True, exist_ok=True)
			g = STEM_PEAK / max(peak(list(stems[k])) for k in ORDER)  # même gain partout : l'équilibre reste
			for k in ORDER:
				ffmpeg(*inputs[k], "-af", f"volume={g:.4f},aresample={OUT_RATE}", "-map_metadata", -1, "-c:a", "pcm_s24le", stems_dir / f"{k}.wav")
	return got
