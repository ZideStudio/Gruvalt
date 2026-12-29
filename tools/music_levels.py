#!/usr/bin/env python3
"""Égalise le volume des musiques (sounds/music, sounds/boss, sounds/trial, dont les versions électro d'Écho) : écrit data/music_levels.json, le gain
(dB) de chaque morceau, que Music ajoute à son volume.

Volume perçu d'un morceau : moyenne de sa sonie intégrée (LUFS, EBU R128) en pleine bande et au-dessus de 200 Hz ; la
seconde compte les morceaux surtout faits de basses (grosse caisse) pour ce qu'on en entend sur des enceintes
ordinaires. Gain : ce qui manque pour atteindre la moyenne des musiques de salle (celles qu'on entend le plus), borné,
plus les corrections à l'oreille (EAR).
À relancer après tout ajout ou changement de musique (ffmpeg requis) :

    python3 tools/music_levels.py
"""
import json
import pathlib
import re
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent
DIRS = ["sounds/music", "sounds/boss", "sounds/bonus", "sounds/trial", "sounds/trial/spare", "sounds/trial/echo"]
EXTS = {".mp3", ".ogg", ".wav"}
LIMIT = (-12.0, 8.0)  # gain minimal et maximal (dB)
OUT = ROOT / "data" / "music_levels.json"
EAR = {"res://sounds/trial/dino.mp3": 2.0}  # retouches après écoute en jeu (dB)


def loudness(path: pathlib.Path, highpass: bool) -> float:
	af = ("highpass=f=200," if highpass else "") + "ebur128"
	err = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", af, "-f", "null", "-"],
		capture_output=True, text=True).stderr
	return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", err)[-1])


def main() -> None:
	level = {}
	for d in DIRS:
		if not (ROOT / d).is_dir():  # trial/spare peut être vide (git ne garde pas un dossier vide)
			continue
		for f in sorted((ROOT / d).iterdir()):
			if f.suffix in EXTS:
				level["res://" + f.relative_to(ROOT).as_posix()] = (loudness(f, False) + loudness(f, True)) / 2.0
	room = [v for k, v in level.items() if k.startswith("res://sounds/music/")]
	target = sum(room) / len(room)
	gains = {k: round(min(max(target - v + EAR.get(k, 0.0), LIMIT[0]), LIMIT[1]), 1) for k, v in level.items()}
	OUT.write_text(json.dumps(gains, indent="\t", ensure_ascii=False) + "\n")
	for k, g in gains.items():
		print(f"{g:+5.1f} dB  {k}")
	print(f"cible : {target:.1f} LUFS (moyenne des musiques de salle)")


if __name__ == "__main__":
	main()
