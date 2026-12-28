"""Bruitages du tri des déchets (sounds/synth/<nom>.wav, mono) : tapis qui avance d'un pas, vérin qui pousse, pépite
jetée au feu, brasero qui crépite (boucle).
"""

import math

from dsp import RATE, add, envelope, noise, samples, seamless, sine, svf, rng


def _crackles(n: int, count: int, g: float) -> list:
	"""Crépitements : petits claquements secs semés au hasard."""
	out = [0.0] * n
	for _ in range(count):
		k = samples(rng.uniform(0.004, 0.012))
		c = [v * math.exp(-i / RATE / 0.002) for i, v in enumerate(svf(noise(k), rng.uniform(2500.0, 6000.0), 1.2, "bp"))]
		add(out, c, rng.randrange(0, max(1, n - k)), g * rng.uniform(0.3, 1.0))
	return out


def belt() -> list:
	"""Tapis qui avance d'un pas : moteur qui ronronne, puis le claquement des rouleaux à l'arrêt."""
	sec = 0.32
	n = samples(sec)
	motor = [v * (0.6 + 0.4 * math.sin(2.0 * math.pi * 38.0 * i / RATE)) for i, v in enumerate(svf(noise(n), 220.0, 2.5, "bp"))]
	x = envelope(motor, 0.03, 0.08)
	add(x, sine(140.0, n, 0.0, 0.05), 0, 0.3)
	clack = [v * math.exp(-i / RATE / 0.015) for i, v in enumerate(svf(noise(samples(0.06)), 1800.0, 3.0, "bp"))]
	add(x, clack, samples(sec - 0.07), 0.9)
	return x


def piston() -> list:
	"""Vérin : chasse d'air brève, puis le choc métallique en butée."""
	n = samples(0.4)
	air = svf(svf(noise(n), 4000.0, 0.7, "hp"), 11000.0, 0.7)
	x = [v * math.exp(-i / RATE / 0.07) for i, v in enumerate(air)]
	add(x, sine(310.0, samples(0.25), 0.0, 0.06), samples(0.08), 0.6)
	add(x, sine(730.0, samples(0.2), 0.0, 0.03), samples(0.08), 0.35)
	return x


def burn() -> list:
	"""Pépite jetée au feu : flamme qui s'emballe et retombe, gerbe de crépitements."""
	sec = 0.9
	n = samples(sec)
	roar = svf(noise(n), lambda t: 300.0 + 1400.0 * math.exp(-t / 0.2), 0.8)
	x = [v * min(1.0, i / samples(0.05)) * math.exp(-i / RATE / 0.35) for i, v in enumerate(roar)]
	add(x, _crackles(n, 40, 0.5), 0)
	return x


def fire() -> list:
	"""Brasero (boucle) : souffle grave qui ondule et crépite."""
	n = samples(3.1)
	x = svf(svf(noise(n), 700.0, 0.6), 60.0, 0.7, "hp")
	sway = svf(noise(n), 3.0, 0.7)
	top = max(abs(v) for v in sway) or 1.0
	x = [v * (0.7 + 0.3 * s / top) for v, s in zip(x, sway)]
	add(x, _crackles(n, 55, 0.35), 0)
	return seamless(x, 0.25)


SOUNDS = {"belt": belt, "piston": piston, "burn": burn, "fire": fire}
