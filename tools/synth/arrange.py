"""Version électro d'un morceau d'Écho (data/piano_songs.json, « electro ») : de 20 à 40 s environ.

Deux passages, chacun joué une fois, dans le rythme de l'œuvre (levée comprise, « pickup », mesure à 3 ou 4 temps,
« meter ») : A, la phrase du jeu, et B (« b »), sa suite dans l'œuvre (ou la phrase transposée : « shift »). Montée
(une mesure : souffle, roulement de caisse claire) ; drop (grosse caisse à chaque temps, clap, charlestons, basse
roulante, accords courts) : A puis B (« repeat » : A deux fois, la seconde doublée au piano) ; pause : nappe qui s'ouvre,
arpège, A au piano du jeu, seul (et B, si A est court) ; le morceau finit là, sur un dernier accord doux et sa
résonance (un second drop répétait le premier). « feel » 3 : charlestons, basse et arpège en triolets, sous une phrase
en triolets (Clair de lune). Pistes séparées (batterie, basse, accords, lead, effets) calées à un même volume,
pompées par la grosse caisse, puis mixées par ffmpeg (mix.py).
"""

import math

import instruments as ins
from dsp import NAMES, RATE, add, midi, pan, rms, samples

SHORT = 4  # A plus court (mesures) : la pause joue aussi B
TAIL = 3.0  # résonance après le dernier temps (s)
LEVELS = {"drums": -14.0, "bass": -17.0, "music": -21.0, "lead": -16.0, "fx": -22.0}  # dBFS efficaces visés
PUMP = {"bass": 0.75, "music": 0.55, "lead": 0.2}  # creux sous chaque grosse caisse (part du volume)


def chord(token: str) -> tuple:
	"""« C#m » -> (1, [0, 3, 7]) ; « G7 » : septième de dominante."""
	root = NAMES[token[0]]
	i = 1
	if len(token) > 1 and token[1] in "#b":
		root += 1 if token[1] == "#" else -1
		i = 2
	quality = token[i:]
	tones = [0, 3, 7] if quality.startswith("m") else [0, 4, 7]
	if quality.endswith("7"):
		tones.append(10)
	return root % 12, tones


def voicing(root: int, tones: list, low: int) -> list:
	"""Notes de l'accord dans l'octave qui part de low (resserrées, comme jouées d'une main)."""
	return sorted(low + (root + t - low) % 12 for t in tones)


class Part:
	"""Un passage : notes (MIDI), durées et levée (temps de la version électro), un accord par mesure (« A|B|… » : la
	mesure partagée à parts égales)."""

	def __init__(self, notes: list, beats: list, chords: list, scale: float, meter: int, pickup: float = 0.0):
		self.notes = notes
		self.beats = [float(b) * scale for b in beats]
		self.chords = chords
		self.meter = meter
		self.pickup = float(pickup) * scale
		self.bars = max(1, math.ceil((sum(self.beats) - self.pickup) / meter - 1e-6))

	def chord(self, rel: float) -> tuple:
		"""Accord au temps rel depuis la première barre du passage."""
		token = self.chords[int(rel // self.meter) % len(self.chords)]
		pieces = token.split("|")
		return chord(pieces[min(int(rel % self.meter / self.meter * len(pieces)), len(pieces) - 1)])


class Song:
	LEVELS = LEVELS  # pistes et leur volume, et le creux de chacune sous la grosse caisse : une version qui
	PUMP = PUMP  # ajoute des pistes (le trailer) redéfinit les deux

	def __init__(self, data: dict):
		e = data["electro"]
		bpm = e["bpm"]
		self.b0, self.b1 = (float(bpm), float(bpm)) if isinstance(bpm, (int, float)) else (float(bpm[0]), float(bpm[1]))
		self.meter = int(e.get("meter", 4))
		self.feel = int(e.get("feel", 4))
		self.subs = (1.0 / 3.0, 2.0 / 3.0) if self.feel == 3 else (0.25, 0.5, 0.75)
		scale = float(e.get("scale", 1.0))
		a = e["a"]
		notes = [midi(x) for x in a.get("notes", data["notes"]).split()]
		beats = a.get("beats", data["beats"])
		self.a = Part(notes, beats, a["chords"], scale, self.meter, a.get("pickup", 0))
		b = e["b"]
		if "shift" in b:  # la phrase transposée (d'octaves : mêmes accords, même levée)
			self.b = Part([m + b["shift"] for m in notes], beats, b.get("chords", a["chords"]), scale, self.meter, a.get("pickup", 0))
		else:
			self.b = Part([midi(x) for x in b["notes"].split()], b["beats"], b["chords"], scale, self.meter, b.get("pickup", 0))
		self.end = e["end"]
		self.plan = []  # (première mesure, passage, jeu) : toutes les phrases, dans l'ordre
		bar, prev = 1, None
		for p in [self.a] * int(a.get("repeat", 1)) + [self.b]:
			self.plan.append((bar, p, "double" if p is prev else "lead"))
			bar, prev = bar + p.bars, p
		self.drop1 = (1, bar)
		self.pause = bar
		for p in [self.a] if self.a.bars >= SHORT else [self.a, self.b]:
			self.plan.append((bar, p, "piano"))
			bar += p.bars
		self.bars = bar  # le dernier accord
		self.length = samples(self.time(self.bars * self.meter) + TAIL)
		self.stems = {k: ([0.0] * self.length, [0.0] * self.length) for k in self.LEVELS}
		self.kicks = []

	def time(self, beat: float) -> float:
		"""Instant du temps beat (s) : tempo constant, ou qui accélère régulièrement de b0 à b1."""
		if self.b1 == self.b0:
			return beat * 60.0 / self.b0
		k = (self.b1 - self.b0) / (self.bars * self.meter)
		return 60.0 / k * math.log((self.b0 + k * beat) / self.b0)

	def put(self, stem: str, sound, beat: float, g: float = 1.0, p: float = 0.0) -> None:
		at = int(self.time(beat) * RATE)
		left, right = self.stems[stem]
		if isinstance(sound, tuple):
			add(left, sound[0], at, g)
			add(right, sound[1], at, g)
		else:
			gl, gr = pan(p)
			add(left, sound, at, g * gl)
			add(right, sound, at, g * gr)

	def chord_at(self, beat: float) -> tuple:
		"""Accord joué au temps beat : celui du passage en cours (la montée du début : celui de A)."""
		start, part = next(((s, p) for s, p, _ in reversed(self.plan) if s * self.meter <= beat), (0, self.a))
		return part.chord(beat - start * self.meter)

	def groove(self, first: int, last: int) -> None:
		"""Le drop, des mesures first à last : batterie, basse roulante, accords courts."""
		for bar in range(first, last):
			for b in range(self.meter):
				beat = bar * self.meter + b
				self.put("drums", ins.kick(), beat)
				self.kicks.append(self.time(beat))
				if b % 2 == 1:
					self.put("drums", ins.clap(), beat, 0.8)
				if self.feel == 3:
					self.put("drums", ins.hat(False), beat + 1.0 / 3.0, 0.3, -0.3)
					self.put("drums", ins.hat(True), beat + 2.0 / 3.0, 0.38, 0.25)
				else:
					self.put("drums", ins.hat(True), beat + 0.5, 0.42, 0.25)
					self.put("drums", ins.hat(False), beat + 0.25, 0.25, -0.3)
					self.put("drums", ins.hat(False), beat + 0.75, 0.35, -0.3)
				for s in self.subs:  # basse entre deux grosses caisses, sur la fondamentale de l'accord
					root = self.chord_at(beat + s)[0]
					sec = round(self.time(beat + s + 0.2) - self.time(beat + s), 2)
					self.put("bass", ins.bass(33 + (root - 33) % 12, sec), beat + s, 0.9 if s == 0.5 else 0.72)
				off = beat + self.subs[-1 if self.feel == 3 else 1]  # accords courts sur le contretemps
				root, tones = self.chord_at(off)
				for m in voicing(root, tones, 60):
					self.put("music", ins.supersaw(m, 0.12, 3200.0, 0.003, 0.06), off, 0.5)

	def phrase(self, part: Part, bar: int, shift: int, piano: bool, g: float, until) -> None:
		"""Le passage part, levée comprise, sa première barre à la mesure bar ; until : la phrase suivante, qui coupe
		une note tenue trop longtemps."""
		pos = bar * self.meter - part.pickup
		for m, d in zip(part.notes, part.beats):
			if piano:
				self.put("lead", ins.piano(m + shift), pos, g, 0.15)
			else:
				hold = max(0.1, min(d, until - pos)) if until is not None else d
				sec = self.time(pos + hold) - self.time(pos)
				self.put("lead", ins.supersaw(m + shift, round(sec * 0.92, 2), 6500.0, 0.004, 0.09), pos, g)
			pos += d

	def phrases(self) -> None:
		"""Toutes les phrases ; une frappe sur chaque nouveau passage du drop."""
		for i, (bar, p, how) in enumerate(self.plan):
			nxt = self.plan[i + 1] if i + 1 < len(self.plan) else None
			until = nxt[0] * self.meter - nxt[1].pickup if nxt else None
			if how == "lead":
				self.hit(bar * self.meter)
			if how == "piano":
				self.phrase(p, bar, 0, True, 1.0, until)
			else:
				self.phrase(p, bar, 0, False, 1.0, until)
				if how == "double":
					self.phrase(p, bar, 0, True, 0.6, until)

	def breakdown(self, first: int, last: int) -> None:
		"""Pause, des mesures first à last : nappe qui s'ouvre, arpège."""
		bars = last - first
		steps = self.meter * (3 if self.feel == 3 else 4)
		for i in range(bars):
			beat0 = (first + i) * self.meter
			root, tones = self.chord_at(beat0)
			sec = self.time(beat0 + self.meter) - self.time(beat0)
			opening = (450.0 * 8.0 ** (i / bars), 450.0 * 8.0 ** ((i + 1) / bars))
			self.put("music", ins.pad(voicing(root, tones, 55), sec, opening), beat0, 0.7)
			for s in range(steps):
				beat = beat0 + s * self.meter / steps
				r, t = self.chord_at(beat)
				arp = voicing(r, t, 67)
				self.put("music", ins.pluck(arp[s % len(arp)]), beat, 0.3, 0.4 if s % 2 else -0.4)

	def buildup(self, bar: int) -> None:
		beat0 = bar * self.meter
		self.put("fx", ins.riser(round(self.time(beat0 + self.meter) - self.time(beat0), 2)), beat0, 0.9)
		for h in (0.0, 1.0, 2.0, 2.5, 3.0, 3.25, 3.5, 3.75, 3.875):
			self.put("drums", ins.snare(), beat0 + h * self.meter / 4.0, 0.2 + 0.5 * h / 4.0)

	def hit(self, beat: float) -> None:
		self.put("fx", ins.impact(), beat)
		self.put("drums", ins.crash(), beat, 0.6)

	def ending(self) -> None:
		"""Après la pause : un accord doux, sans frappe ni grosse caisse, qui résonne."""
		beat = self.bars * self.meter
		root, tones = chord(self.end)
		self.put("drums", ins.crash(), beat, 0.3)
		self.put("music", ins.pad(voicing(root, tones, 55), TAIL - 0.4, (3000.0, 700.0)), beat, 0.9)
		self.put("bass", ins.piano(root % 12 + 36), beat, 0.8)  # le grave, sans l'écho du lead
		for m in voicing(root, tones, 60):
			self.put("lead", ins.supersaw(m, 1.2, 3000.0, 0.004, 0.4), beat, 0.25)
			self.put("lead", ins.piano(m + 12), beat, 0.6)

	def pump(self) -> None:
		"""Sidechain : la basse, les accords et un peu le lead s'effacent sous chaque grosse caisse."""
		curve = [1.0] * self.length
		span = int(0.35 * RATE)
		fall = [1.0 - math.exp(-i / (0.11 * RATE)) for i in range(span)]
		for t in self.kicks:
			at = int(t * RATE)
			end = min(self.length, at + span)
			curve[at:end] = [min(c, f) for c, f in zip(curve[at:end], fall)]
		for stem, depth in self.PUMP.items():
			for ch in self.stems[stem]:
				ch[:] = [v * (1.0 - depth + depth * c) for v, c in zip(ch, curve)]

	def level(self) -> None:
		for stem, target in self.LEVELS.items():
			chans = self.stems[stem]
			g = 10.0 ** (target / 20.0) / rms(chans)
			for ch in chans:
				ch[:] = [v * g for v in ch]


def render(data: dict) -> tuple:
	"""Pistes de la version électro, et l'écho du lead (s : croche pointée au tempo de départ)."""
	song = Song(data)
	song.buildup(0)
	song.groove(*song.drop1)
	song.breakdown(song.pause, song.bars)
	song.phrases()
	song.ending()
	song.pump()
	song.level()
	return song.stems, 0.75 * 60.0 / song.b0
