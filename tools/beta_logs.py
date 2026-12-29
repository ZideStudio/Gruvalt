#!/usr/bin/env python3
"""Lecture des logs d'analyse de la démo et de la bêta fermée (format : scripts/telemetry/CLAUDE.md).

Prend ce que renvoient les testeurs : dossiers beta_logs, dossiers de session, ou zips (lus sans être extraits), autant
qu'on veut à la fois. Le résumé (beta_report.py) est court exprès : il se colle tel quel dans une conversation.

    python3 tools/beta_logs.py logs.zip autre.zip     # résumé : étages face au joueur simulé, épreuves, boss, bugs, perf
    python3 tools/beta_logs.py beta_logs --sessions   # une ligne par session
    python3 tools/beta_logs.py beta_logs --timeline 2026-12-29_15   # chronologie des sessions dont le nom contient ce texte
    python3 tools/beta_logs.py beta_logs --raw        # tout, en JSON, une ligne par ligne de log
    python3 tools/beta_logs.py beta_logs --dev        # compte aussi les parties où la console dev a servi
"""
import argparse
import json
import re
import sys
import zipfile
import zlib
from pathlib import Path

import beta_report

KEY, MAGIC = b"gruvalt-beta", b"GLG1"  # LogSession.KEY, LogSession.MAGIC
FILES = ("jeu", "bugs", "perf")
MOST = 1 << 26  # octets d'un fichier au plus (LogSession.FILE_MAX) : ces fichiers viennent d'inconnus
TEXT = 1 << 28  # et, une fois décompressé
## Ce que le résumé lit de chaque genre de ligne : une ligne à qui il en manque est écartée, et comptée (Session.lost).
NEEDS = {"save": "run", "floor": "p f max", "state": "played", "time": "p f do tool", "buy": "id lvl price", "tally": "n",
	"mission": "money feat", "floor_missions": "at n of", "slot": "bet gain", "refused": "why to", "page": "id s", "bonus": "do", "trial": "do kind lvl boss common rush",
	"boss": "do f", "bug": "id type text at stack place", "again": "n", "crash": "t how at tail", "hitch": "ms at", "gap": "s at", "cols": "cols"}


def lines(raw):
	"""Lignes d'un fichier .glog. Un bloc abîmé (jeu tué pendant l'écriture) est sauté : on se recale sur le suivant."""
	at, left = raw.find(MAGIC), TEXT
	while at >= 0 and left > 0:
		size = int.from_bytes(raw[at + 4:at + 8], "little")
		block = raw[at + 8:at + 8 + size]
		unzip, text = zlib.decompressobj(31), b""
		try:
			text = unzip.decompress(bytes(c ^ KEY[i % len(KEY)] for i, c in enumerate(block)), left)
		except zlib.error:
			pass
		left -= len(text)
		at += 8 + size if unzip.eof else 4
		for row in text.decode("utf-8", "replace").splitlines():
			try:
				yield json.loads(row)
			except ValueError:
				pass
		at = raw.find(MAGIC, at)


def found(path):
	"""(session, fichier, octets) de chaque .glog du dossier ou du zip."""
	path = Path(path)
	if path.suffix == ".glog":
		yield path.resolve().parent.name, path.stem, path.read_bytes()
		return
	if path.is_dir():
		for p in sorted(path.rglob("*.glog")):
			if p.stat().st_size <= MOST:
				yield p.parent.name, p.stem, p.read_bytes()
		return
	with zipfile.ZipFile(path) as z:
		for i in sorted(z.infolist(), key=lambda i: i.filename):
			parts = i.filename.replace("\\", "/").split("/")
			if parts[-1].endswith(".glog") and len(parts) > 1 and i.file_size <= MOST and "__MACOSX" not in parts:
				yield parts[-2], parts[-1][:-5], z.read(i)


class Session:
	"""Une session : ses trois fichiers, et son en-tête (édition, installation…)."""

	def __init__(self, name):
		self.name = name
		self.rows = {f: [] for f in FILES}
		self.head = {}
		self.lost = 0

	def add(self, file, raw):
		for r in lines(raw):
			if isinstance(r, dict) and r.get("k") == "session":
				self.head = self.head or r
			elif isinstance(r, list) and r or isinstance(r, dict) and all(x in r for x in ["t", "k"] + NEEDS.get(r.get("k"), "").split()):
				self.rows[file].append(r)
			else:
				self.lost += 1

	def of(self, file, kind):
		return [r for r in self.rows[file] if isinstance(r, dict) and r.get("k") == kind]

	@property
	def dev(self):
		"""La console dev a servi : ce n'est plus une vraie partie."""
		return bool(self.of("jeu", "dev")) or bool(self.head.get("forced"))

	@property
	def length(self):
		return max([r["t"] if isinstance(r, dict) else r[0] for f in FILES for r in self.rows[f]] or [0])


def read(paths):
	"""Sessions de tous les chemins, dans l'ordre ; envoyée deux fois, sa version la plus longue (elle ne fait que grandir)."""
	best = {}
	for p in paths:
		try:
			for name, file, raw in found(p):
				if file in FILES and len(raw) > len(best.get((name, file), b"")):
					best[(name, file)] = raw
		except (OSError, zipfile.BadZipFile) as e:
			print("%s : ni dossier, ni zip, ni .glog lisible (%s)" % (p, e), file=sys.stderr)
	out = {}
	for (name, file), raw in sorted(best.items()):
		out.setdefault(name, Session(name)).add(file, raw)
	return [out[n] for n in sorted(out)]


def clean(text):
	"""Texte venu d'un log, sans caractère de contrôle (couleurs de terminal, retours en arrière)."""
	return re.sub(r"[^\S \n]|[\x00-\x09\x0b-\x1f\x7f-\x9f]", " ", str(text))


def timeline(s):
	print("== %s · %s %s" % (s.name, s.head.get("edition"), s.head.get("game")))
	skip = {"t", "k"}
	rows = [r for f in ("jeu", "bugs") for r in s.rows[f] if isinstance(r, dict) and r.get("k") not in ("settings", "state", "time")]
	for r in sorted(rows, key=lambda r: r.get("t", 0)):
		rest = " ".join("%s=%s" % (k, json.dumps(v, ensure_ascii=False, separators=(",", ":"))) for k, v in r.items() if k not in skip)
		print("%3d:%02d  %-8s %s" % (int(r.get("t", 0)) // 60, int(r.get("t", 0)) % 60, clean(r.get("k")), clean(rest)[:300]))


if __name__ == "__main__":
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("paths", nargs="+", help="dossiers ou zips")
	ap.add_argument("--raw", action="store_true", help="tout, en JSON")
	ap.add_argument("--sessions", action="store_true", help="une ligne par session")
	ap.add_argument("--timeline", metavar="TEXTE", help="chronologie des sessions dont le nom contient ce texte")
	ap.add_argument("--dev", action="store_true", help="compter les parties où la console dev a servi")
	args = ap.parse_args()
	found_all = read(args.paths)
	if not found_all:
		sys.exit("Aucun fichier .glog trouvé")
	if args.raw:
		for s in found_all:
			for f in FILES:
				for r in s.rows[f]:
					print(json.dumps({"session": s.name, "file": f, "line": r}, ensure_ascii=False))
	elif args.timeline is not None:
		for s in found_all:
			if args.timeline in s.name:
				timeline(s)
	elif args.sessions:
		for s in found_all:
			print(clean(beta_report.one(s)))
	else:
		print(clean(beta_report.report(found_all, args.dev)))
