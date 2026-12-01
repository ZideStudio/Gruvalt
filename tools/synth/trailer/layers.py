"""Couches qui reviennent d'une section à l'autre : nappes, sub, batterie du drop, cuivres, toms, arpèges, contre-chant
du chœur, réponses, bégaiement d'avant drop.
"""

import instruments as ins
import voices as v
from arrange import voicing
from dsp import midi

M = 4  # temps par mesure
TOMS = (52, 49, 45, 42)  # roulement de toms, du haut vers le bas


def runs(t, b0: float, b1: float) -> list:
	"""Accords des temps b0 à b1, par demi-mesure, les mêmes à la suite fondus en un : [temps, (fondamentale, notes),
	durée en temps]."""
	out = []
	beat = b0
	while beat < b1 - 1e-6:
		span = min(2.0, b1 - beat)
		chord = t.chord_at(beat)
		if out and out[-1][1] == chord:
			out[-1][2] += span
		else:
			out.append([beat, chord, span])
		beat += span
	return out


def pads(t, first: int, last: int, low: int, opening: tuple, g: float) -> None:
	"""Nappe sur les accords des mesures first à last ; filtre qui file de opening[0] à opening[1] Hz sur le passage."""
	lo, hi = opening
	total = (last - first) * M
	for beat, (root, tones), beats in runs(t, first * M, last * M):
		u0 = (beat - first * M) / total
		u1 = (beat + beats - first * M) / total
		sweep = (lo * (hi / lo) ** u0, lo * (hi / lo) ** u1)
		t.put("music", ins.pad(voicing(root, tones, low), t.seconds(beat, beats), sweep), beat, g)


def sub(root: int) -> int:
	"""Note du sub pour une fondamentale : de sol1 à fa#2 (49 à 92 Hz)."""
	return 31 + (root - 31) % 12


def subline(t, b0: float, b1: float, g: float = 1.0) -> None:
	"""Sub-basse tenue sur la fondamentale de chaque accord, des temps b0 à b1."""
	for beat, (root, _), beats in runs(t, b0, b1):
		t.put("sub", v.subnote(sub(root), t.seconds(beat, beats)), beat, g)


def groove(t, first: int, last: int, busy: bool) -> None:
	"""Le drop, des mesures first à last : grosse caisse à chaque temps, clap doublé d'une caisse claire, charlestons
	accentués, basse roulante qui saute à l'octave, accords courts sur le contretemps, sub tenu ; busy : charleston
	sur le temps et notes fantômes en plus."""
	for bar in range(first, last):
		for b in range(M):
			beat = bar * M + b
			t.kick(beat)
			if b % 2 == 1:
				t.put("drums", ins.clap(), beat, 0.8)
				t.put("drums", ins.snare(), beat, 0.3)
			t.put("drums", ins.hat(True), beat + 0.5, 0.42 if busy else 0.36, 0.25)
			t.put("drums", ins.hat(False), beat + 0.25, 0.24, -0.3)
			t.put("drums", ins.hat(False), beat + 0.75, 0.32, -0.3)
			if busy:
				t.put("drums", ins.hat(False), beat, 0.16, 0.35)
				if b in (1, 3):
					t.put("drums", ins.snare(), beat + 0.75, 0.1, -0.2)
			for s in t.subs:
				root = t.chord_at(beat + s)[0]
				up = 12 if s == 0.75 and b % 2 == 1 else 0
				t.put("bass", ins.bass(33 + (root - 33) % 12 + up, t.seconds(beat + s, 0.2)), beat + s, 0.9 if s == 0.5 else 0.72)
			root, tones = t.chord_at(beat + 0.5)
			for m in voicing(root, tones, 60):
				t.put("music", ins.supersaw(m, 0.12, 3200.0, 0.003, 0.06), beat + 0.5, 0.5)
		if bar % 2 == 1 and bar != last - 1:  # relance toutes les deux mesures
			for h, g in ((3.5, 0.25), (3.75, 0.35)):
				t.put("drums", ins.snare(), bar * M + h, g, 0.15)
	subline(t, first * M, last * M)


def stabs(t, part, bar: int, g: float) -> None:
	"""Accords de cuivres frappés sur les notes longues du motif (fa#, fa, mi : les appuis de Grieg)."""
	for m, at, d in t.notes(part, bar):
		if d >= 1:
			root, tones = t.chord_at(at)
			for n in voicing(root, tones, 52):
				t.put("brass", v.brass(n, t.seconds(at, 0.6), 0.03), at, g)


def fill(t, bar: int, g: float = 0.55) -> None:
	"""Roulement de toms sur le dernier temps de la mesure."""
	for k, m in enumerate(TOMS):
		t.put("drums", v.tom(m), bar * M + 3 + k * 0.25, g * (0.75 + 0.1 * k), 0.4 - 0.25 * k)


def arp(t, first: int, last: int, g: float) -> None:
	"""Arpège en doubles croches sur les accords, de part et d'autre de la stéréo."""
	for s in range((last - first) * 16):
		beat = first * M + s * 0.25
		root, tones = t.chord_at(beat)
		notes = voicing(root, tones, 67)
		t.put("music", ins.pluck(notes[s % len(notes)]), beat, g, 0.45 if s % 2 else -0.45)


def counter(t, line: tuple, bar: int, g: float, vowel: str, octave: bool = False, attack: float = 0.25, grow: float = 0.0) -> None:
	"""Contre-chant du chœur (score.LINE_A, LINE_B) : notes longues qui descendent ; octave : doublé à l'octave grave ;
	grow : gain ajouté d'ici la fin de la phrase."""
	beat = bar * M
	total = sum(line[1])
	for name, beats in zip(line[0].split(), line[1]):
		m = midi(name)
		notes = (m - 12, m) if octave else (m,)
		gain = g + grow * (beat - bar * M) / total
		t.put("strings", v.choir(notes, t.seconds(beat, beats), vowel, attack), beat, gain)
		beat += beats


def answer(t, part, bar: int, g: float) -> None:
	"""Réponse dans la note longue qui finit la phrase : l'accord qui dégringole en doubles croches."""
	end = bar * M + sum(part.beats)
	root, tones = t.chord_at(end - 1)
	notes = sorted(voicing(root, tones, 72) + voicing(root, tones, 60), reverse=True)
	for k, m in enumerate(notes):
		t.put("music", ins.pluck(m), end - 1.5 + k * 0.25, g * (1.0 - 0.08 * k), 0.5 - 0.2 * k)


def stutter(t, m: int, beat: float, g: float) -> None:
	"""Bégaiement d'avant drop : la note répétée en doubles puis en triples croches, de plus en plus fort et brillant."""
	hits = [beat + k * 0.25 for k in range(4)] + [beat + 1.0 + k * 0.125 for k in range(7)]
	for k, at in enumerate(hits):
		u = k / (len(hits) - 1)
		t.put("lead", ins.supersaw(m, 0.06, round(1500.0 + 5500.0 * u, -2), 0.002, 0.02), at, g * (0.35 + 0.65 * u))


def ostinato(t, b0: float, b1: float, g0: float, g1: float) -> None:
	"""Cordes en spiccato : doubles croches fondamentale, octave, quinte, octave, au grave ; de plus en plus fort."""
	steps = int((b1 - b0) * 4)
	for s in range(steps):
		beat = b0 + s * 0.25
		root = t.chord_at(beat)[0]
		low = 47 + (root - 47) % 12
		m = low + (0, 12, 7, 12)[s % 4]
		t.put("music", v.pizz(m), beat, g0 + (g1 - g0) * s / steps, -0.3 if s % 2 else 0.3)
