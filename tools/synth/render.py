#!/usr/bin/env python3
"""Sons générés de Gruvalt, sans dépendance Python (ffmpeg pour les versions électro) :
- notes du piano d'Écho, do4 à do6 (sounds/piano/<midi>.wav, mono 16 bits) ;
- version électro de chaque morceau d'Écho (sounds/event/echo/<id>.mp3), d'après data/piano_songs.json ;
- bruitages des épreuves (sounds/synth/<nom>.wav, mono 16 bits).

	python3 tools/synth/render.py               # tout
	python3 tools/synth/render.py notes         # seulement les notes ; aussi : echo [id…], sfx [nom…]

Après un changement des versions électro : python3 tools/music_levels.py
"""

import json
import pathlib
import sys
import time

import arrange
import instruments
import mix
import sfx
from dsp import peak, write

ROOT = pathlib.Path(__file__).resolve().parents[2]
SONGS = ROOT / "data" / "piano_songs.json"
KEYS = range(60, 85)  # le clavier du piano : do4 à do6


def notes() -> None:
	out = ROOT / "sounds" / "piano"
	out.mkdir(parents=True, exist_ok=True)
	for m in KEYS:
		x = instruments.piano(m)
		write(str(out / f"{m}.wav"), [x], 0.8 / peak([x]))
	print(f"notes : {len(KEYS)} fichiers")


def echo(ids: list) -> None:
	out = ROOT / "sounds" / "event" / "echo"
	out.mkdir(parents=True, exist_ok=True)
	for song in json.loads(SONGS.read_text())["songs"]:
		if ids and song["id"] not in ids:
			continue
		start = time.time()
		stems, delay = arrange.render(song)
		mix.master(stems, delay, str(out / f"{song['id']}.mp3"))
		print(f"{song['id']} : {time.time() - start:.0f} s de calcul")


def effects(names: list) -> None:
	out = ROOT / "sounds" / "synth"
	out.mkdir(parents=True, exist_ok=True)
	for name, make in sfx.SOUNDS.items():
		if names and name not in names:
			continue
		x = make()
		write(str(out / f"{name}.wav"), [x], 0.85 / peak([x]))
	print(f"bruitages : {len(names) or len(sfx.SOUNDS)}")


if __name__ == "__main__":
	what = sys.argv[1] if len(sys.argv) > 1 else "all"
	rest = sys.argv[2:]
	if what in ("all", "notes"):
		notes()
	if what in ("all", "sfx"):
		effects(rest if what == "sfx" else [])
	if what in ("all", "echo"):
		echo(rest if what == "echo" else [])
