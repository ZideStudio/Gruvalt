#!/usr/bin/env python3
"""Musique de trailer de Gruvalt : « Dans l'antre du roi de la montagne » (Grieg, domaine public), le morceau n°3
d'Écho, en version longue (~1 min) avec le synthé des versions électro (tools/synth). Sorties dans trailer/ (ignoré
par Godot et par git) : WAV 48 kHz 24 bits, MP3 320 kbits/s, cues_<version>.txt (instant de chaque section et frappe, pour le
montage) ; --stems : les pistes séparées, sans écho ni réverbération.

	python3 tools/synth/trailer/trailer.py [--stems]
"""

import json
import pathlib
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(1, str(HERE.parent))

import master  # noqa: E402
from dsp import RATE  # noqa: E402
import score  # noqa: E402
import drops  # noqa: E402
import sections  # noqa: E402

ROOT = HERE.parents[2]
OUT = ROOT / "trailer"
VERSION = "v2"  # dans le nom des fichiers : les versions précédentes restent à côté
NAME = f"mountain_king_trailer_{VERSION}"
ORDER = (sections.horns, sections.intro, sections.rise, drops.chorus, sections.breath, drops.climax, drops.outro)


def main() -> None:
	start = time.time()
	data = next(s for s in json.loads((ROOT / "data" / "piano_songs.json").read_text())["songs"] if s["id"] == "mountain_king")
	song = score.Trailer(data)
	for section in ORDER:
		section(song)
	song.pump()
	song.level()
	OUT.mkdir(exist_ok=True)
	got = master.master(song.stems, 0.75 * 60.0 / score.ECHO_BPM, OUT / f"{NAME}.wav", OUT / f"{NAME}.mp3",
		OUT / f"stems_{VERSION}" if "--stems" in sys.argv else None)
	cues = sorted(song.cues)
	lines = [f"{int(t // 60)}:{t % 60:06.3f}  {label}" for t, label in cues]
	(OUT / f"cues_{VERSION}.txt").write_text("\n".join(lines) + "\n")
	print("\n".join(lines))
	print(f"durée : {song.length / RATE:.1f} s ; sonie : {got['input_i']} LUFS, crête : {got['input_tp']} dBTP ; "
		f"limiteur : {got['limiter']:.1f} dB au plus fort ; {time.time() - start:.0f} s de calcul")


if __name__ == "__main__":
	main()
