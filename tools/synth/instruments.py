"""Instruments des versions électro d'Écho et notes du piano du jeu. Chaque son est rendu une fois, puis gardé en cache
(mêmes réglages, même son) : une phrase rejouée ne coûte que son mixage. Mono : une liste ; stéréo : (gauche, droite).
"""

import math

from dsp import RATE, add, envelope, gain, hz, noise, pan, samples, saw, sine, svf, rng

DETUNE = (-0.2, -0.1, 0.0, 0.1, 0.2)  # supersaw : écart de chaque voix (demi-tons)
SPREAD = (-0.85, -0.45, 0.0, 0.45, 0.85)  # et sa place dans la stéréo
_cache = {}


def cached(fn):
	def wrap(*args):
		key = (fn.__name__,) + args
		if key not in _cache:
			_cache[key] = fn(*args)
		return _cache[key]
	return wrap


@cached
def kick() -> list:
	"""Sinus qui plonge de 165 à 44 Hz, saturé, avec un clic d'attaque."""
	n = samples(0.42)
	out = [0.0] * n
	ph = 0.0
	for i in range(n):
		t = i / RATE
		ph += 2.0 * math.pi * (44.0 + 121.0 * math.exp(-t / 0.035)) / RATE
		a = 1.0 if t < 0.012 else math.exp(-(t - 0.012) / 0.16)
		out[i] = math.tanh(1.8 * math.sin(ph) * a) * 0.95
	click = svf(noise(samples(0.006)), 5000.0, 0.7, "hp")
	add(out, [v * (1.0 - i / len(click)) for i, v in enumerate(click)], 0, 0.35)
	return out


@cached
def clap() -> list:
	"""Trois claquements de bruit rapprochés puis une queue, en bande vers 1,3 kHz."""
	n = samples(0.32)
	x = noise(n)
	for i in range(n):
		t = i / RATE
		e = 0.0
		for d in (0.0, 0.011, 0.023):
			if t >= d:
				e = max(e, math.exp(-(t - d) / 0.0045))
		if t > 0.023:
			e = max(e, 0.55 * math.exp(-(t - 0.023) / 0.085))
		x[i] *= e
	return gain(svf(svf(x, 1300.0, 1.1, "bp"), 650.0, 0.7, "hp"), 2.4)


@cached
def hat(opened: bool) -> list:
	n = samples(0.3 if opened else 0.06)
	tau = 0.11 if opened else 0.018
	return [v * math.exp(-i / RATE / tau) for i, v in enumerate(svf(noise(n), 7500.0, 0.8, "hp"))]


@cached
def snare() -> list:
	n = samples(0.25)
	body = sine(185.0, n, 0.0, 0.05)
	x = svf(noise(n), 1800.0, 0.6, "hp")
	return [0.6 * x[i] * math.exp(-i / RATE / 0.09) + 0.5 * body[i] for i in range(n)]


@cached
def crash() -> list:
	"""Bruit aigu à longue tenue et quelques partiels métalliques."""
	n = samples(2.6)
	out = svf(noise(n), 4200.0, 0.7, "hp")
	for f, a in ((3150.0, 0.1), (4730.0, 0.08), (5690.0, 0.06), (7210.0, 0.05)):
		add(out, sine(f, n, rng.random()), 0, a)
	return [v * math.exp(-i / RATE / 0.85) * min(1.0, i / 90.0) for i, v in enumerate(out)]


@cached
def riser(sec: float) -> list:
	"""Souffle qui monte : bruit dans une bande qui file de 300 Hz à 9 kHz, plus un sifflement qui grimpe."""
	n = samples(sec)
	y = svf(noise(n), lambda t: 300.0 * 30.0 ** (t / sec), 2.2, "bp")
	ph = 0.0
	for i in range(n):
		u = i / n
		ph += 2.0 * math.pi * 180.0 * 8.0 ** u / RATE
		y[i] = (1.6 * y[i] + 0.22 * math.sin(ph)) * u * u
	return y


@cached
def impact() -> list:
	"""Coup sourd de début de drop : un sinus grave qui retombe, et un souffle bref."""
	n = samples(1.6)
	out = [0.0] * n
	ph = 0.0
	for i in range(n):
		t = i / RATE
		ph += 2.0 * math.pi * (30.0 + 40.0 * math.exp(-t / 0.25)) / RATE
		out[i] = math.sin(ph) * math.exp(-t / 0.55)
	burst = svf(noise(samples(0.4)), 900.0, 0.7, "lp")
	add(out, [v * math.exp(-i / RATE / 0.08) for i, v in enumerate(burst)], 0, 0.6)
	return out


@cached
def bass(m: int, sec: float) -> list:
	"""Deux dents de scie à peine désaccordées et un sinus, filtre qui se referme vite : la basse roulante."""
	n = samples(sec)
	f = hz(m)
	a = saw(f * 0.997, n)
	b = saw(f * 1.003, n, 0.37)
	s = sine(f, n)
	y = svf([(p + q) * 0.5 + 0.6 * r for p, q, r in zip(a, b, s)], lambda t: 260.0 + 2300.0 * math.exp(-t / 0.06), 1.1)
	return envelope(y, 0.003, 0.01, sec - 0.012)


@cached
def supersaw(m: int, sec: float, cutoff: float, attack: float, release: float) -> tuple:
	"""Cinq dents de scie désaccordées, étalées en stéréo, filtrées : le lead et les accords courts."""
	n = samples(sec + release * 4.0)
	left = [0.0] * n
	right = [0.0] * n
	for d, p in zip(DETUNE, SPREAD):
		w = saw(hz(m + d), n, rng.random())
		gl, gr = pan(p)
		add(left, w, 0, gl * 0.36)
		add(right, w, 0, gr * 0.36)
	return (envelope(svf(left, cutoff, 0.8), attack, release, sec), envelope(svf(right, cutoff, 0.8), attack, release, sec))


@cached
def pluck(m: int) -> list:
	"""Note pincée : filtre grand ouvert qui se referme en 50 ms."""
	n = samples(0.35)
	y = svf(saw(hz(m), n, 0.1), lambda t: 350.0 + 5000.0 * math.exp(-t / 0.05), 1.2)
	return [v * math.exp(-i / RATE / 0.16) for i, v in enumerate(y)]


def pad(notes: list, sec: float, opening: tuple) -> tuple:
	"""Nappe : accord tenu, montée lente, filtre qui s'ouvre de opening[0] à opening[1] Hz sur sa durée."""
	n = samples(sec + 1.0)
	left = [0.0] * n
	right = [0.0] * n
	lo, hi = opening
	for m in notes:
		for d, p in zip(DETUNE[1:4], SPREAD[1:4]):
			w = saw(hz(m + d * 0.6), n, rng.random())
			gl, gr = pan(p)
			add(left, w, 0, gl * 0.3)
			add(right, w, 0, gr * 0.3)
	sweep = lambda t: lo * (hi / lo) ** min(1.0, t / sec)
	return (envelope(svf(left, sweep, 0.9), 0.35, 0.3, sec), envelope(svf(right, sweep, 0.9), 0.35, 0.3, sec))


@cached
def piano(m: int) -> list:
	"""Note de piano par synthèse additive : partiels un peu inharmoniques (cordes raides), deux cordes à peine
	désaccordées qui battent dans le grave du son, marteau frappé au huitième de la corde (partiels 8 et 16 éteints),
	aigus qui s'éteignent plus vite, petit bruit de marteau à l'attaque."""
	n = samples(1.9)
	f0 = hz(m)
	stiff = 0.00025 * 2.0 ** ((m - 60) / 24.0)
	base = 1.7 - 0.6 * (m - 60) / 24.0  # tenue du fondamental (s)
	out = [0.0] * n
	k = 1
	while k <= 24:
		fk = k * f0 * math.sqrt(1.0 + stiff * k * k)
		if fk > 12000.0:
			break
		a = abs(math.sin(math.pi * k / 8.0)) / k ** 1.1
		tau = base / (1.0 + 0.35 * (k - 1))
		strings = (-0.7, 0.7) if k <= 4 else (0.0,)
		for cents in strings:
			add(out, sine(fk * 2.0 ** (cents / 1200.0), n, rng.random() * 0.1, tau), 0, a / len(strings))
		k += 1
	hammer = svf(noise(samples(0.03)), 2800.0, 0.7)
	add(out, [v * math.exp(-i / RATE / 0.004) for i, v in enumerate(hammer)], 0, 0.12)
	return envelope(out, 0.0015, 0.05, 1.75)
