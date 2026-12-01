"""Seconde moitié du trailer : le refrain, l'apothéose et ses accords martelés, la fin en douceur."""

import instruments as ins
import voices as v
from arrange import voicing
from layers import M, answer, arp, counter, fill, groove, pads, stabs, subline
from score import LINE_A, LINE_B

BM = (11, [0, 3, 7])  # si mineur


def chorus(t) -> None:
	"""Le refrain : B deux fois sur le drop. La première, lead, cuivres et réponses ; la seconde, doublée à l'octave
	grave et au piano, sur un arpège, une batterie plus serrée et le contre-chant du chœur."""
	bar = t.start["chorus"]
	groove(t, bar, bar + 4, False)
	groove(t, bar + 4, bar + 8, True)
	for k, first in enumerate((bar, bar + 4)):
		t.hit(first * M)
		t.put("fx", v.downlifter(1.5), first * M, 0.3)
		t.cue(first * M, "drop" if k == 0 else "chorus 2")
		t.phrase(t.b, first, 0, False, 1.0, None)
		stabs(t, t.b, first, 0.6)
		answer(t, t.b, first, 0.35)
		if k:
			t.phrase(t.b, first, -12, False, 0.45, None)
			t.phrase(t.b, first, 0, True, 0.6, None)
			arp(t, first, first + 4, 0.2)
			counter(t, LINE_B, first, 0.8, "a")
		fill(t, first + 3)
	t.before("fx", v.reverse(1.0), (bar + 4) * M, 0.35)


def hammer(t, beat: float, first: bool) -> None:
	"""Un accord de si mineur martelé par tout l'orchestre, chœur qui crie avec lui."""
	root, tones = BM
	t.kick(beat, 1.0, False)
	t.put("drums", v.timpani(35), beat, 0.8)
	t.put("drums", ins.crash(), beat, 0.6 if first else 0.35)
	t.put("fx", ins.impact(), beat, 0.7)
	t.put("bass", ins.bass(35, 0.3), beat, 1.0)
	t.put("sub", v.subnote(35, 0.4), beat, 1.0)
	t.put("strings", v.choir((59, 62, 66, 71), 0.3, "a", 0.01), beat, 0.9)
	for n in voicing(root, tones, 47) + voicing(root, tones, 59):
		t.put("brass", v.brass(n, 0.3, 0.02), beat, 0.75)
	for n in voicing(root, tones, 60):
		t.put("lead", ins.supersaw(n, 0.25, 5000.0, 0.003, 0.12), beat, 0.5)
		t.put("lead", ins.piano(n), beat, 0.6)


def climax(t) -> None:
	"""Apothéose : A en octaves sur le drop le plus serré, chœur en octaves sur son contre-chant, arpège, timbales à
	chaque temps, nappe grande ouverte ; puis trois accords martelés et le silence."""
	bar = t.start["climax"]
	groove(t, bar, bar + 4, True)
	t.hit(bar * M)
	t.put("fx", v.downlifter(1.5), bar * M, 0.3)
	t.phrase(t.a, bar, 0, False, 1.0, None)
	t.phrase(t.a, bar, 12, False, 0.5, None)
	t.phrase(t.a, bar, 0, True, 0.7, None)
	stabs(t, t.a, bar, 0.75)
	answer(t, t.a, bar, 0.35)
	counter(t, LINE_A, bar, 1.0, "a", True)
	arp(t, bar, bar + 4, 0.18)
	pads(t, bar, bar + 4, 55, (2500.0, 6000.0), 0.4)
	for i in range(4):
		b = (bar + i) * M
		if i:
			t.put("drums", ins.crash(), b, 0.45)
		for k in range(M):
			root = t.chord_at(b + k)[0]
			t.put("drums", v.timpani(35 + (root - 35) % 12), b + k, 0.55 if k == 0 else 0.35)
	fill(t, bar + 3, 0.7)
	b = (bar + 4) * M
	for k in range(3):
		hammer(t, b + k, k == 0)
	t.cue(b, "hits")
	t.cue(b + 3, "stop")


def outro(t) -> None:
	"""Fin en douceur : A au piano, une octave haut, des clochettes de boîte à musique avec lui, ralenti, sur une
	nappe qui se referme et un sub qui suit les accords ; l'accord final, un chœur bouche fermée."""
	bar = t.start["outro"]
	for m, at, d in t.notes(t.a, bar):
		t.put("lead", ins.piano(m + 12), at, 0.7, 0.1)
		t.put("lead", ins.piano(m), at, 0.3, -0.1)
		t.put("music", v.bell(m + 12), at, 0.22, 0.3)
	pads(t, bar, bar + 4, 52, (1400.0, 450.0), 0.3)
	subline(t, bar * M, (bar + 4) * M, 0.5)
	t.ending()
	end = t.bars * M
	t.put("strings", v.choir((59, 62, 66), 3.5, "m", 0.6), end, 0.35)
	t.put("sub", v.sub(35, 3.0), end, 0.4)
	t.put("music", v.bell(95), end, 0.18)
