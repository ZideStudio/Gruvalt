"""Sons propres au trailer, en cache comme ceux d'instruments.py (qui reste tel quel : les sons du jeu ne bougent pas).
"""

import math

import instruments as ins
from dsp import RATE, TABLE, add, envelope, hz, noise, pan, rng, samples, saw, saw_table, sine, svf
from instruments import cached

BRASS = (-0.07, 0.0, 0.07)  # cuivre : écart de ses voix (demi-tons)
# Formants (Hz, gain) des voyelles du chœur : « a » ouvert, « o » sombre, « m » bouche fermée
VOWELS = {
	"a": ((700.0, 1.0), (1150.0, 0.55), (2700.0, 0.2)),
	"o": ((450.0, 1.0), (850.0, 0.45), (2500.0, 0.12)),
	"m": ((280.0, 1.0), (900.0, 0.12), (2300.0, 0.04)),
}


@cached
def pizz(m: int) -> list:
	"""Corde pincée grave, à la manière des violoncelles de Grieg : attaque sèche, filtre qui se ferme en 25 ms."""
	n = samples(0.45)
	f = hz(m)
	x = [0.7 * a + 0.6 * b for a, b in zip(saw(f, n, 0.2), sine(f, n))]
	y = svf(x, lambda t: 170.0 + 2600.0 * math.exp(-t / 0.025), 1.0)
	return [v * math.exp(-i / RATE / 0.13) for i, v in enumerate(y)]


@cached
def brass(m: int, sec: float, swell: float) -> tuple:
	"""Cuivre : dents de scie à peine désaccordées, saturées, filtre qui s'ouvre en swell secondes (cors tenus) ou
	presque d'un coup (accords frappés)."""
	n = samples(sec + 0.8)
	left, right = [0.0] * n, [0.0] * n
	for d, p in zip(BRASS, (-0.5, 0.0, 0.5)):
		w = saw(hz(m + d), n, 0.13 + p)
		gl, gr = pan(p)
		add(left, w, 0, gl * 0.45)
		add(right, w, 0, gr * 0.45)
	cutoff = lambda t: 380.0 + 2600.0 * min(1.0, t / swell)
	out = []
	for ch in (left, right):
		y = [math.tanh(1.6 * v) for v in svf(ch, cutoff, 1.1)]
		out.append(envelope(y, min(swell, 0.6), 0.18, sec))
	return tuple(out)


@cached
def drum(m: int, decay: float) -> list:
	"""Peau accordée : timbale (decay long) ou tom (court). Fondamental qui retombe à peine, partiels 1,5 et 2, coup
	de mailloche filtré."""
	n = samples(decay * 3.0)
	f = hz(m)
	out = [0.0] * n
	ph = 0.0
	for i in range(n):
		t = i / RATE
		ph += 2.0 * math.pi * f * (1.0 + 0.08 * math.exp(-t / 0.035)) / RATE
		v = math.sin(ph) * math.exp(-t / decay)
		v += 0.35 * math.sin(1.5 * ph) * math.exp(-t / (decay * 0.5))
		v += 0.18 * math.sin(2.0 * ph) * math.exp(-t / (decay * 0.35))
		out[i] = v
	hit = svf(noise(samples(0.07)), 600.0, 0.8)
	add(out, [v * math.exp(-i / RATE / 0.015) for i, v in enumerate(hit)], 0, 0.7)
	return [math.tanh(1.4 * v) for v in out]


def timpani(m: int) -> list:
	return drum(m, 0.5)


def tom(m: int) -> list:
	return drum(m, 0.2)


@cached
def sub(m: int, sec: float) -> list:
	"""Bourdon grave : sinus à peine saturé (audible sur de petits haut-parleurs), montée et descente lentes."""
	n = samples(sec + 1.5)
	x = [math.tanh(1.5 * v) for v in sine(hz(m), n)]
	return envelope(x, min(1.2, sec * 0.4), 0.45, sec)


@cached
def reverse(sec: float) -> list:
	"""Crash à l'envers : il enfle jusqu'à la frappe qui suit."""
	x = ins.crash()[::-1]
	return x[-samples(sec):]


def vsaw(f: float, n: int, phase: float, rate: float, depth: float) -> list:
	"""Dent de scie à bande limitée avec vibrato (rate Hz, depth : écart relatif de fréquence) : un chanteur, un
	archet."""
	tab = saw_table(f * (1.0 + depth))
	inc = f * TABLE / RATE
	p = (phase % 1.0) * TABLE
	w = 2.0 * math.pi * rate / RATE
	start = 2.0 * math.pi * phase
	out = [0.0] * n
	for i in range(n):
		j = int(p)
		v = tab[j]
		out[i] = v + (tab[j + 1] - v) * (p - j)
		p += inc * (1.0 + depth * math.sin(w * i + start))
		if p >= TABLE:
			p -= TABLE
	return out


def ensemble(notes: tuple, n: int, voices: tuple, rate: float, depth: float) -> tuple:
	"""Plusieurs interprètes par note (écart en demi-tons, place dans la stéréo), chacun son vibrato."""
	left, right = [0.0] * n, [0.0] * n
	for m in notes:
		for d, p in voices:
			w = vsaw(hz(m + d), n, rng.random(), rate * (0.85 + 0.3 * rng.random()), depth)
			gl, gr = pan(p)
			add(left, w, 0, gl * 0.3)
			add(right, w, 0, gr * 0.3)
	return left, right


@cached
def choir(notes: tuple, sec: float, vowel: str, attack: float) -> tuple:
	"""Chœur : trois chanteurs par note, filtrés par les formants d'une voyelle (les mêmes quelle que soit la note)."""
	n = samples(sec + 0.9)
	out = []
	for ch in ensemble(notes, n, ((-0.08, -0.6), (0.0, 0.0), (0.08, 0.6)), 5.0, 0.004):
		y = [0.0] * n
		for f, g in VOWELS[vowel]:
			add(y, svf(ch, f, 6.0, "bp"), 0, g)
		add(y, svf(ch, 380.0, 0.7), 0, 0.6)  # le corps des voix
		out.append(envelope(y, attack, 0.3, sec))
	return tuple(out)


@cached
def tremolo(notes: tuple, sec: float, swell: float) -> tuple:
	"""Cordes en trémolo : archets qui frottent douze fois par seconde, filtre qui s'ouvre avec la montée."""
	n = samples(sec + 0.7)
	out = []
	for ch in ensemble(notes, n, ((-0.06, -0.5), (0.06, 0.5)), 5.5, 0.003):
		y = svf(ch, lambda t: 900.0 + 2400.0 * min(1.0, t / max(swell, 0.05)), 0.9)
		y = [v * (0.5 + 0.5 * abs(math.sin(math.pi * 12.0 * i / RATE))) for i, v in enumerate(y)]
		out.append(envelope(y, swell, 0.25, sec))
	return tuple(out)


@cached
def bell(m: int) -> list:
	"""Clochette de boîte à musique (modulation de fréquence : partiels inharmoniques qui s'éteignent vite)."""
	n = samples(1.6)
	f = hz(m)
	top = 2.0 * min(1.0, 1000.0 / f)  # moins de partiels dans l'aigu : pas de repliement
	out = [0.0] * n
	for i in range(n):
		t = i / RATE
		mod = top * math.exp(-t / 0.12) * math.sin(2.0 * math.pi * 3.5 * f * t)
		out[i] = math.sin(2.0 * math.pi * f * t + mod) * math.exp(-t / 0.45) * min(1.0, i / 40.0)
	return out


@cached
def tick(high: bool) -> list:
	"""Tic-tac d'horloge : un bois sec, aigu ou grave."""
	n = samples(0.05)
	body = sine(2100.0 if high else 1500.0, n, 0.0, 0.006)
	click = svf(noise(n), 3500.0, 1.5, "bp")
	return [0.7 * b + 0.4 * c * math.exp(-i / RATE / 0.004) for i, (b, c) in enumerate(zip(body, click))]


@cached
def subnote(m: int, sec: float) -> list:
	"""Sub-basse : sinus un peu saturé (son harmonique 3 le fait entendre sur de petits haut-parleurs)."""
	n = samples(sec + 0.2)
	return envelope([math.tanh(1.8 * v) for v in sine(hz(m), n)], 0.006, 0.05, sec)


@cached
def drop(sec: float) -> list:
	"""Chute de sub : un sinus qui plonge de 95 à 28 Hz en s'éteignant (le grondement des respirations)."""
	n = samples(sec)
	out = [0.0] * n
	ph = 0.0
	for i in range(n):
		u = i / n
		ph += 2.0 * math.pi * 95.0 * (28.0 / 95.0) ** u / RATE
		out[i] = math.tanh(2.0 * math.sin(ph)) * (1.0 - u) ** 1.3 * min(1.0, i / 220.0)
	return out


@cached
def downlifter(sec: float) -> list:
	"""Souffle qui redescend après une frappe : la montée à l'envers."""
	return ins.riser(sec)[::-1]
