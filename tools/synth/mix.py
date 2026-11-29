"""Mixage par ffmpeg des pistes d'une version électro : écho sur le lead, réverbération par convolution (réponse
impulsionnelle générée ici) envoyée par les accords, le lead et les effets, limiteur, puis MP3 sans métadonnées.
"""

import math
import pathlib
import subprocess
import tempfile

from dsp import RATE, noise, samples, write

ORDER = ("drums", "bass", "music", "lead", "fx")


def impulse(path: str, sec: float = 2.4) -> None:
	"""Réponse impulsionnelle d'une grande salle : bruit qui décroît, de plus en plus sourd, deux canaux différents
	(largeur stéréo), après 18 ms de pré-délai."""
	n = samples(sec)
	pre = samples(0.018)
	chans = []
	for _ in range(2):
		x = noise(n)
		y = [0.0] * n
		lp = 0.0
		for i in range(pre, n):
			t = (i - pre) / RATE
			a = 0.35 + 0.6 * math.exp(-t / 0.4)  # le filtre se referme : les aigus meurent d'abord
			lp += a * (x[i] - lp)
			y[i] = lp * math.exp(-t / 0.55)
		chans.append(y)
	write(path, chans, 0.9)


def master(stems: dict, delay: float, out: str) -> None:
	with tempfile.TemporaryDirectory() as tmp:
		args = ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error"]
		for k in ORDER:
			p = str(pathlib.Path(tmp) / (k + ".wav"))
			write(p, list(stems[k]))
			args += ["-i", p]
		ir = str(pathlib.Path(tmp) / "ir.wav")
		impulse(ir)
		args += ["-i", ir]
		d = int(delay * 1000.0)
		graph = (
			f"[3:a]aecho=1.0:1.0:{d}|{2 * d}:0.3|0.16[lead];"
			"[2:a]asplit=2[m1][m2];[lead]asplit=2[l1][l2];[4:a]asplit=2[f1][f2];"
			"[m2][l2][f2]amix=inputs=3:normalize=0:weights=0.6 0.45 0.7[send];"
			"[send][5:a]afir=dry=0:wet=1[verb];"
			"[0:a][1:a][m1][l1][f1][verb]amix=inputs=6:normalize=0:weights=1 1 1 1 1 0.45,"
			"volume=-3dB,alimiter=limit=0.79:level=0:attack=3:release=60[out]"
		)
		args += ["-filter_complex", graph, "-map", "[out]", "-map_metadata", "-1", "-ar", str(RATE),
			"-c:a", "libmp3lame", "-q:a", "2", out]
		subprocess.run(args, check=True)
