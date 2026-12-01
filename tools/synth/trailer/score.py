"""Partition de la musique de trailer : « Dans l'antre du roi de la montagne » (Grieg), d'après l'entrée mountain_king
de data/piano_songs.json. A : la phrase du jeu, en si mineur ; B : sa réponse en fa# mineur (electro.b). Forme de
Grieg (A A B B A), son accelerando, ses accords martelés, puis une reprise douce au piano.

Hérite d'arrange.Song (pistes, put, groove, buildup, hit, phrase, ending, pump, level) ; seul le tempo change : une
rampe par section (SECTIONS), au lieu d'une seule pour tout le morceau.
"""

import math

import arrange
import instruments as ins
from dsp import RATE, add, midi, samples

METER = 4
# (section, mesures, tempo au début, tempo à la fin) : le tempo file en ligne droite d'un bout à l'autre de la section
SECTIONS = (
	("horns", 2, 116.0, 116.0),  # si tenu des cors, comme chez Grieg
	("intro", 4, 116.0, 116.0),  # A en pizzicato grave
	("rise", 4, 116.0, 132.0),  # A à sa hauteur, la batterie s'installe
	("chorus", 8, 132.0, 146.0),  # B deux fois : le refrain
	("breath", 2, 146.0, 146.0),  # respiration avant l'apothéose
	("climax", 5, 146.0, 160.0),  # A en octaves, puis les accords martelés
	("outro", 4, 96.0, 72.0),  # A au piano, ralenti ; l'accord final suit
)
TAIL = 5.0  # résonance de l'accord final (s)
ECHO_BPM = 140.0  # écho du lead : croche pointée à ce tempo
# dBFS efficaces visés : ceux du jeu, basse plus forte, et les pistes du trailer (sub, cordes et chœur, cuivres)
LEVELS = dict(arrange.LEVELS, bass=-14.0, sub=-14.5, strings=-22.0, brass=-20.0)
PUMP = dict(arrange.PUMP, sub=0.85, strings=0.25)  # le sub s'efface presque sous chaque grosse caisse
# Contre-chants du chœur : une ligne qui descend chromatiquement sous chaque passage (notes, durées en temps)
LINE_A = ("D4 C#4 C4 B3 A3", (4, 2, 2, 4, 4))
LINE_B = ("A3 G#3 G3 F#3 E3", (4, 2, 2, 4, 4))


class Trailer(arrange.Song):
	LEVELS = LEVELS
	PUMP = PUMP

	def __init__(self, data: dict):
		e = data["electro"]
		self.meter = METER
		self.feel = 4
		self.subs = (0.25, 0.5, 0.75)
		self.a = arrange.Part([midi(x) for x in data["notes"].split()], data["beats"], e["a"]["chords"], 1.0, METER)
		b = e["b"]
		self.b = arrange.Part([midi(x) for x in b["notes"].split()], b["beats"], b["chords"], 1.0, METER)
		self.end = e["end"]
		self.start = {}  # section -> première mesure
		self.ramps = []  # (premier temps, temps, tempo de départ, tempo d'arrivée, instant de départ)
		bar, t = 0, 0.0
		for name, bars, b0, b1 in SECTIONS:
			self.start[name] = bar
			self.ramps.append((bar * METER, bars * METER, b0, b1, t))
			t += self._span(bars * METER, b0, b1, bars * METER)
			bar += bars
		self.bars = bar  # l'accord final
		self.b0 = self.b1 = ECHO_BPM
		s = self.start
		self.plan = [  # (première mesure, passage, jeu) : les accords de chaque instant (chord_at)
			(0, self.a, "horns"), (s["intro"], self.a, "intro"), (s["rise"], self.a, "rise"),
			(s["chorus"], self.b, "chorus"), (s["chorus"] + 4, self.b, "chorus"),
			(s["breath"], self.a, "breath"), (s["climax"], self.a, "climax"), (s["outro"], self.a, "outro"),
		]
		self.length = samples(self.time(self.bars * METER) + TAIL)
		self.stems = {k: ([0.0] * self.length, [0.0] * self.length) for k in self.LEVELS}
		self.kicks = []
		self.cues = [(self.time(self.start[name] * METER), name) for name, *_ in SECTIONS]
		self.cues.append((self.time(self.bars * METER), "final chord"))

	@staticmethod
	def _span(x: float, b0: float, b1: float, beats: float) -> float:
		"""Durée (s) des x premiers temps d'une rampe de beats temps, de b0 à b1 ; au-delà, le tempo d'arrivée."""
		if x > beats:
			return Trailer._span(beats, b0, b1, beats) + (x - beats) * 60.0 / b1
		if b1 == b0:
			return x * 60.0 / b0
		k = (b1 - b0) / beats
		return 60.0 / k * math.log((b0 + k * x) / b0)

	def time(self, beat: float) -> float:
		first, beats, b0, b1, t0 = next((r for r in reversed(self.ramps) if r[0] <= beat), self.ramps[0])
		return t0 + self._span(beat - first, b0, b1, beats)

	def notes(self, part: arrange.Part, bar: int, count: int = 0):
		"""(note, temps, durée en temps) du passage part posé à la mesure bar ; count : ses count premières notes."""
		pos = bar * METER - part.pickup
		pairs = list(zip(part.notes, part.beats))
		for m, d in pairs[:count] if count else pairs:
			yield m, pos, d
			pos += d

	def seconds(self, beat: float, beats: float) -> float:
		return round(self.time(beat + beats) - self.time(beat), 2)

	def before(self, stem: str, sound, beat: float, g: float = 1.0) -> None:
		"""Son qui finit pile au temps beat (crash inversé)."""
		at = int(self.time(beat) * RATE)
		chans = sound if isinstance(sound, tuple) else (sound, sound)
		for ch, src in zip(self.stems[stem], chans):
			add(ch, src, at - len(src), g)

	def kick(self, beat: float, g: float = 1.0, pump: bool = True) -> None:
		self.put("drums", ins.kick(), beat, g)
		if pump:
			self.kicks.append(self.time(beat))

	def cue(self, beat: float, label: str) -> None:
		self.cues.append((self.time(beat), label))
