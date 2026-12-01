"""Première moitié du trailer, jusqu'au drop : cors, ouverture en pizzicato, montée ; et la respiration d'avant
l'apothéose. Pistes : drums, bass, sub, music (nappes, pizzicati, arpèges, accords courts), strings (trémolos, chœur),
brass, lead, fx.
"""

import instruments as ins
import voices as v
from arrange import voicing
from layers import M, counter, ostinato, pads, runs, stutter, subline
from score import LINE_A

BM = (11, [0, 3, 7])  # si mineur


def horns(t) -> None:
	"""Le si tenu des cors sur un trémolo de cordes en quinte à vide ; un grondement qui dure toute l'ouverture."""
	b0 = t.start["horns"] * M
	sec = t.seconds(b0, 2 * M)
	t.put("brass", v.brass(47, round(sec + 0.4, 2), 1.6), b0, 0.8)
	t.put("brass", v.brass(59, round(sec + 0.4, 2), 2.2), b0, 0.45)
	t.put("strings", v.tremolo((47, 54), round(sec + 0.3, 2), 2.5), b0, 0.5)
	t.put("sub", v.sub(35, t.seconds(b0, 6 * M)), b0, 0.75)
	t.put("sub", v.drop(2.5), b0, 0.6)
	t.put("fx", ins.impact(), b0, 0.9)
	t.before("fx", v.reverse(1.2), t.start["intro"] * M, 0.3)


def intro(t) -> None:
	"""A en pizzicato grave, doublé d'une basse sèche ; trémolo en quintes sur chaque accord, cœur qui bat (double
	coup), tic-tac, nappe fermée."""
	bar = t.start["intro"]
	for m, at, d in t.notes(t.a, bar):
		t.put("music", v.pizz(m - 12), at, 0.9, -0.1)
		t.put("bass", ins.bass(m - 24, 0.3 if d >= 1 else 0.14), at, 0.55)
	pads(t, bar, bar + 4, 52, (260.0, 560.0), 0.22)
	for beat, (root, _), beats in runs(t, bar * M, (bar + 4) * M):
		low = 47 + (root - 47) % 12
		t.put("strings", v.tremolo((low, low + 7), round(t.seconds(beat, beats) + 0.2, 2), 0.4), beat, 0.32)
	for i in range(4):
		b = (bar + i) * M
		for k in (0, 2) if i >= 2 else (0,):
			t.kick(b + k, 0.55 if k == 0 else 0.45, False)
			t.kick(b + k + 0.25, 0.28, False)
		for k in range(M):
			t.put("drums", v.tick(k % 2 == 0), b + k, 0.2 if k % 2 == 0 else 0.13, 0.35 if k % 2 else -0.35)
		for k in range(16):
			if k % 4 == 2:
				t.put("drums", ins.hat(False), b + k * 0.25, 0.12, 0.3)
			elif i >= 2 and k % 2 == 1:
				t.put("drums", ins.hat(False), b + k * 0.25, 0.05, -0.3)


def rise(t) -> None:
	"""A à la hauteur du jeu (pluck, piano), cordes en spiccato, chœur qui monte, batterie qui s'installe, sub ;
	bégaiement de la dernière note, souffle et roulement."""
	bar = t.start["rise"]
	for m, at, d in t.notes(t.a, bar):
		t.put("music", ins.pluck(m), at, 0.5, 0.2)
		t.put("music", v.pizz(m - 12), at, 0.35, -0.2)
		t.put("lead", ins.piano(m), at, 0.55)
	pads(t, bar, bar + 4, 55, (450.0, 3600.0), 0.38)
	ostinato(t, (bar + 1) * M, (bar + 3) * M + 3, 0.18, 0.4)
	counter(t, LINE_A, bar, 0.25, "o", attack=0.8, grow=0.15)
	for i in range(4):
		b = (bar + i) * M
		last = i == 3  # dernier temps : le roulement seul
		for k in range(M - 1 if last else M):
			if i >= 2 or k % 2 == 0:
				t.kick(b + k, 0.65 + 0.1 * i, i >= 2)
			if i >= 1 and k % 2 == 1:
				t.put("drums", ins.clap(), b + k, 0.35 + 0.12 * i)
		for k in range(12 if last else 16):
			t.put("drums", ins.hat(k % 4 == 2), b + k * 0.25, (0.08 + 0.07 * i) * (1.3 if k % 2 == 0 else 1.0), 0.25 if k % 2 else -0.25)
		for k in range(7 if last else 8):
			pos = b + k * 0.5
			root = t.chord_at(pos)[0]
			t.put("bass", ins.bass(33 + (root - 33) % 12, t.seconds(pos, 0.3)), pos, 0.5 + 0.12 * i)
	subline(t, (bar + 2) * M, (bar + 3) * M + 3, 0.75)
	t.buildup(bar + 3)
	stutter(t, t.a.notes[-1], (bar + 3) * M + 2, 0.55)
	t.before("fx", v.reverse(1.5), (bar + 4) * M, 0.7)


def breath(t) -> None:
	"""Respiration (la place du titre) : la batterie se tait ; grondement qui plonge, chœur et trémolo aigu qui
	enflent, le premier bout du motif au grave puis à sa hauteur, tic-tac, roulement de timbales et de caisse claire."""
	bar = t.start["breath"]
	b0 = bar * M
	sec = t.seconds(b0, 2 * M)
	t.put("fx", ins.impact(), b0, 1.0)
	t.put("sub", v.drop(2.2), b0, 0.9)
	t.put("fx", v.downlifter(1.6), b0, 0.35)
	t.put("music", ins.pad(voicing(*BM, 52), sec, (500.0, 1800.0)), b0, 0.4)
	t.put("strings", v.choir((59, 62, 66), sec, "a", 1.5), b0, 0.6)
	t.put("strings", v.tremolo((71, 74, 78), sec, 2.5), b0, 0.28)
	t.put("fx", ins.riser(sec), b0, 0.9)
	for m, at, d in t.notes(t.a, bar, 7):
		t.put("music", v.pizz(m - 12), at, 0.85)
	for m, at, d in t.notes(t.a, bar + 1, 7):
		t.put("music", ins.pluck(m), at, 0.55)
		t.put("lead", ins.piano(m), at, 0.5)
	for k in range(M):
		t.put("drums", v.tick(k % 2 == 0), b0 + k, 0.2, 0.35 if k % 2 else -0.35)
	t.put("drums", v.timpani(35), b0, 0.6)
	for k in range(16):  # timbales en doubles croches sur la seconde mesure, crescendo
		t.put("drums", v.timpani(35), b0 + M + k * 0.25, 0.15 + 0.5 * k / 15)
	roll = (2.0, 3.0, 4.0, 4.5, 5.0, 5.5, 6.0, 6.25, 6.5, 6.75, 7.0, 7.125, 7.25, 7.375, 7.5, 7.625)
	for h in roll:
		t.put("drums", ins.snare(), b0 + h, 0.12 + 0.6 * h / 8.0)
	t.before("fx", v.reverse(1.5), (bar + 2) * M, 0.8)
	t.cue(b0, "title")
