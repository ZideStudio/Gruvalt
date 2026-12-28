"""Bruitages de la sortie au 0 et du tableau électrique (sounds/synth/<nom>.wav, mono) : cœur, souffle court, vent
mort (boucle), éclat de fusible, tonnerre (coup de foudre au loin, grondement d'un éclair dans les nuages).
"""

import math

from dsp import RATE, add, noise, samples, seamless, svf


def heart() -> list:
	"""Battement de cœur : deux coups sourds (« boum-boum »), graves et étouffés, qui tombent un peu en hauteur."""
	n = samples(0.6)
	x = [0.0] * n
	for at, f, g in [(0.0, 58.0, 1.0), (0.17, 50.0, 0.7)]:
		k = samples(0.18)
		ph, thump = 0.0, []
		for i in range(k):
			t = i / RATE
			ph += 2.0 * math.pi * f * (1.0 + 0.8 * math.exp(-t / 0.025)) / RATE
			thump.append(math.sin(ph) * math.exp(-t / 0.05))
		add(x, thump, samples(at), g)
	return svf(x, 200.0, 0.7)


def breath() -> list:
	"""Souffle court, qui siffle un peu : on inspire mal."""
	n = samples(1.2)
	x = svf(svf(noise(n), lambda t: 900.0 + 700.0 * t, 1.4, "bp"), 200.0, 0.7, "hp")
	return [v * math.sin(math.pi * i / n) ** 3 for i, v in enumerate(x)]


def dead_wind() -> list:
	"""Vent mort (boucle) : souffle grave et creux qui enfle et retombe lentement."""
	n = samples(4.0)
	x = svf(svf(noise(n), lambda t: 320.0 + 180.0 * math.sin(2.0 * math.pi * 0.5 * t), 1.1), 50.0, 0.7, "hp")
	return seamless([v * (0.7 + 0.3 * math.sin(2.0 * math.pi * 0.25 * i / RATE)) for i, v in enumerate(x)], 0.5)


def fuse_pop() -> list:
	"""Fusible qui éclate : craquement de verre, puis étincelle qui grésille."""
	n = samples(0.55)
	x = [v * math.exp(-i / RATE / 0.025) for i, v in enumerate(svf(noise(n), 3200.0, 0.7, "hp"))]
	fizz = svf(noise(n), 6500.0, 2.5, "bp")
	add(x, [v * math.exp(-i / RATE / 0.14) * (0.5 + 0.5 * math.sin(2.0 * math.pi * 41.0 * i / RATE)) for i, v in enumerate(fizz)], samples(0.02), 0.7)
	return x


def _roll(n: int, cutoff: float, decay: float, rate: float) -> list:
	"""Grondement qui roule : bruit grave, par vagues irrégulières, qui s'éteint."""
	x = svf(svf(noise(n), cutoff, 0.8), 28.0, 0.7, "hp")
	out = []
	for i, v in enumerate(x):
		t = i / RATE
		swell = 0.55 + 0.45 * math.sin(2.0 * math.pi * rate * t) * math.sin(2.0 * math.pi * rate * 0.37 * t + 1.3)
		out.append(v * (1.0 - math.exp(-t / 0.12)) * math.exp(-t / decay) * swell)
	return out


def thunder() -> list:
	"""Coup de foudre au loin : claquement sec qui se déchire, puis grondement qui roule et s'éteint."""
	n = samples(5.0)
	x = _roll(n, 190.0, 1.4, 1.6)
	crack = svf(noise(samples(0.5)), 1400.0, 0.7, "hp")
	add(x, [v * math.exp(-i / RATE / 0.05) * (0.6 + 0.4 * math.sin(2.0 * math.pi * 23.0 * i / RATE)) for i, v in enumerate(crack)], 0, 0.8)
	return x


def thunder_far() -> list:
	"""Éclair dans les nuages : seulement le grondement, plus sourd et plus long."""
	return _roll(samples(5.5), 120.0, 1.8, 1.1)


SOUNDS = {"heart": heart, "breath": breath, "dead_wind": dead_wind, "fuse_pop": fuse_pop, "thunder": thunder,
	"thunder_far": thunder_far}
