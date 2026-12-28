"""Bruitages des épreuves et des hologrammes, tous synthétisés (sounds/synth/<nom>.wav, mono) : détecteur, gaz, inondation, lasers, vol.
Les boucles se referment sans couture (seamless) ou durent un nombre entier de périodes.
"""

import math

from dsp import RATE, add, envelope, hz, noise, samples, seamless, sine, svf, rng


def _sweep(n: int, f, amp=None) -> list:
	"""Sinus dont la fréquence suit f(t) (Hz), volume amp(t)."""
	out = [0.0] * n
	ph = 0.0
	for i in range(n):
		t = i / RATE
		ph += 2.0 * math.pi * f(t) / RATE
		out[i] = math.sin(ph) * (amp(t) if amp else 1.0)
	return out


def _bubbles(n: int, count: int, g: float) -> list:
	"""Bulles : petits sifflements qui montent (300 à 1100 Hz en 25 ms), semés au hasard."""
	out = [0.0] * n
	for _ in range(count):
		f0 = rng.uniform(300.0, 700.0)
		k = samples(0.03)
		b = _sweep(k, lambda t, f0=f0: f0 * (1.0 + 18.0 * t), lambda t: math.exp(-t / 0.008))
		add(out, b, rng.randrange(0, max(1, n - k)), g * rng.uniform(0.4, 1.0))
	return out


def hiss() -> list:
	"""Sifflement de gaz (boucle) : souffle aigu qui palpite."""
	n = samples(2.7)
	x = svf(svf(noise(n), 2500.0, 0.7, "hp"), 9000.0, 0.7)
	wobble = svf(noise(n), 6.0, 0.7)
	top = max(abs(v) for v in wobble) or 1.0
	return seamless([v * (0.75 + 0.25 * w / top) for v, w in zip(x, wobble)], 0.25)


def valve() -> list:
	"""Grincement du volant : résonance métallique qui bouge."""
	y = svf(noise(samples(0.45)), lambda t: 900.0 + 500.0 * math.sin(2.0 * math.pi * 7.0 * t), 9.0, "bp")
	return envelope(y, 0.02, 0.08, 0.3)


def water() -> list:
	"""Eau qui coule (boucle) : grondement sourd et bulles."""
	n = samples(3.3)
	x = svf(svf(noise(n), 900.0, 0.6), 120.0, 0.7, "hp")
	add(x, _bubbles(n, 70, 0.35), 0)
	return seamless(x, 0.3)


def splash() -> list:
	"""Bloc qui tombe dans l'eau : gerbe, coup sourd, bulles."""
	n = samples(0.7)
	x = [v * math.exp(-i / RATE / 0.12) for i, v in enumerate(svf(noise(n), 1700.0, 0.8, "bp"))]
	add(x, sine(90.0, n, 0.0, 0.08), 0, 0.8)
	add(x, _bubbles(n, 14, 0.3), samples(0.05))
	return envelope(x, 0.002, 0.1, 0.5)


def laser_charge() -> list:
	"""Émetteur qui se charge : sifflement qui grimpe et vibre."""
	sec = 0.6
	return _sweep(samples(sec), lambda t: 250.0 * 5.0 ** (t / sec),
		lambda t: (t / sec) ** 1.5 * (0.8 + 0.2 * math.sin(2.0 * math.pi * 30.0 * t)))


def laser_hum() -> list:
	"""Bourdonnement d'un faisceau (boucle d'une seconde : 110 périodes pile)."""
	n = samples(1.0)
	body = svf(saw(110.0, 2 * n), 1800.0, 1.2)[n:]  # la seconde où le filtre est établi : pas de clic au bouclage
	return [0.6 * a + 0.35 * b for a, b in zip(sine(110.0, n), body)]


def laser_zap() -> list:
	"""Faisceau touché : décharge qui plonge."""
	n = samples(0.28)
	x = _sweep(n, lambda t: 180.0 + 1400.0 * math.exp(-t / 0.05), lambda t: math.exp(-t / 0.09))
	add(x, [v * math.exp(-i / RATE / 0.03) for i, v in enumerate(svf(noise(n), 3000.0, 0.8, "hp"))], 0, 0.5)
	return x


def hoop() -> list:
	"""Cerceau franchi : arpège de cloche vif."""
	out = [0.0] * samples(1.0)
	for start, m in ((0.0, 88), (0.06, 92), (0.12, 95)):
		for ratio, a, tau in ((1.0, 1.0, 0.45), (2.76, 0.35, 0.2), (5.4, 0.15, 0.1)):
			add(out, sine(hz(m) * ratio, samples(0.8), 0.0, tau), samples(start), a * 0.4)
	return out


def rotor() -> list:
	"""Hélices du Roombot volant (boucle d'une seconde) : 60 passages de pales et un bourdon."""
	n = samples(1.1)  # une seconde, plus le fondu qui referme la boucle
	air = svf(noise(n), 1200.0, 0.7)
	x = [a * (0.5 + 0.5 * math.cos(2.0 * math.pi * 60.0 * i / RATE)) ** 3 for i, a in enumerate(air)]
	add(x, sine(120.0, n), 0, 0.25)
	return seamless(x, 0.1)


def tile() -> list:
	"""Dalle qui remonte : souffle qui monte, petit choc en place."""
	sec = 0.4
	n = samples(sec)
	x = svf(noise(n), lambda t: 300.0 * 7.0 ** (t / sec), 1.5, "bp")
	x = [v * (i / n) ** 2 for i, v in enumerate(x)]
	add(x, sine(70.0, samples(0.15), 0.0, 0.04), samples(sec - 0.08), 0.9)
	return x


def rumble() -> list:
	"""Ventre qui gargouille : grondement grave qui ondule, quelques bulles sourdes."""
	sec = 1.3
	n = samples(sec)
	x = svf(noise(n), lambda t: 140.0 + 90.0 * math.sin(2.0 * math.pi * 3.0 * t), 3.0, "bp")
	x = [v * (0.5 + 0.5 * math.sin(2.0 * math.pi * 5.0 * i / RATE)) ** 2 for i, v in enumerate(x)]
	add(x, _sweep(n, lambda t: 70.0 + 40.0 * math.sin(2.0 * math.pi * 2.0 * t), lambda t: 0.5 * math.sin(math.pi * t / sec)), 0, 1.0)
	return envelope(x, 0.15, 0.4, 0.75)


def fart() -> list:
	"""Prout : buzz grave à hauteur tremblante, qui s'effondre."""
	sec = 0.55
	n = samples(sec)
	x = _sweep(n, lambda t: 95.0 - 40.0 * t / sec + 14.0 * math.sin(2.0 * math.pi * 31.0 * t), lambda t: 1.0)
	x = [math.tanh(2.5 * v) for v in x]
	x = svf(x, lambda t: 700.0 - 400.0 * t / sec, 1.2)
	return envelope(x, 0.02, 0.18, 0.3)


def gulp() -> list:
	"""Gorgée : petit glouglou qui plonge."""
	x = [0.0] * samples(0.5)
	for k, t0 in enumerate((0.0, 0.2)):
		b = _sweep(samples(0.14), lambda t, k=k: 520.0 - 260.0 * t / 0.14 - 60.0 * k, lambda t: math.exp(-t / 0.05))
		add(x, b, samples(t0), 0.8)
	return x


def flush() -> list:
	"""Chasse d'eau : cascade qui tourbillonne et se vide en gargouillant."""
	sec = 2.6
	n = samples(sec)
	x = svf(svf(noise(n), lambda t: 1800.0 - 900.0 * t / sec, 0.7), 150.0, 0.7, "hp")
	x = [v * (0.55 + 0.45 * math.sin(2.0 * math.pi * 2.5 * i / RATE)) for i, v in enumerate(x)]
	add(x, _bubbles(n, 35, 0.5), 0, 1.0)
	return envelope(x, 0.12, 0.8, sec - 0.9)


def _sell(tier: int) -> list:
	"""Pépite avalée par le collecteur, selon son cours (1 : très bas … 5 : très haut) : souffle bref qui monte, et une
	note qui tombe (bas), reste (normal) ou monte (haut) ; très court, il en tombe des rafales."""
	n = samples(0.17)
	x = svf(noise(n), lambda t: 600.0 + 30000.0 * t, 1.4, "bp")
	x = [v * min(1.0, i / samples(0.006)) * math.exp(-i / RATE / 0.04) for i, v in enumerate(x)]
	a, b = [(330.0, 165.0), (392.0, 311.0), (523.0, 523.0), (587.0, 784.0), (659.0, 1319.0)][tier - 1]
	add(x, _sweep(n, lambda t: a * (b / a) ** min(1.0, t / 0.09), lambda t: min(1.0, t / 0.004) * math.exp(-t / 0.05)), 0, 0.6)
	if tier == 1:
		add(x, sine(98.0, n, 0.0, 0.04), 0, 0.5)  # coup sourd : ça ne vaut rien
	if tier == 5:
		add(x, sine(2637.0, n, 0.0, 0.035), samples(0.06), 0.3)  # éclat : ça paie
	return x


def market_news() -> list:
	"""Le cours du marché a changé : trois notes vives qui montent, comme un téléscripteur."""
	n = samples(0.55)
	x = [0.0] * n
	for k, f in enumerate((880.0, 1175.0, 1568.0)):
		add(x, sine(f, n, 0.0, 0.1), samples(0.08 * k), 0.5)
		add(x, sine(f * 2.0, n, 0.0, 0.05), samples(0.08 * k), 0.15)
	return envelope(x, 0.003, 0.08)


def _crush(x: list, hold: int, bits: int) -> list:
	"""Grain numérique des hologrammes : échantillons tenus hold fois et quantifiés sur bits."""
	q = 2 ** (bits - 1)
	out = [0.0] * len(x)
	v = 0.0
	for i, s in enumerate(x):
		if i % hold == 0:
			v = round(s * q) / q
		out[i] = v
	return out


def holo_step() -> list:
	"""Pas d'un hologramme : petit coup sourd et tic numérique, très court (joué bas)."""
	n = samples(0.14)
	x = sine(95.0, n, 0.0, 0.035)
	add(x, [v * math.exp(-i / RATE / 0.012) for i, v in enumerate(svf(noise(n), 2600.0, 1.4, "bp"))], 0, 0.5)
	return _crush(x, 3, 7)


def holo_hum() -> list:
	"""Bourdonnement d'un hologramme (boucle d'une seconde, périodes entières) : nappe douce qui palpite, scintillement."""
	n = samples(1.0)
	base = [0.5 * a + 0.2 * b + 0.08 * c for a, b, c in zip(sine(220.0, n), sine(440.0, n), sine(660.0, n))]
	out = []
	for i, (v, s) in enumerate(zip(base, sine(1760.0, n))):
		t = i / RATE
		out.append(v * (0.75 + 0.25 * math.sin(2.0 * math.pi * 6.0 * t)) + 0.05 * s * (0.5 + 0.5 * math.sin(2.0 * math.pi * 3.0 * t)))
	return out


def holo_hit() -> list:
	"""Coup de pioche d'un hologramme : choc métallique numérisé et petite décharge qui plonge, bien différent des
	nôtres (sounds/pickaxe) : on entend miner les autres."""
	n = samples(0.38)
	x = [0.0] * n
	for f, g, d in [(1180.0, 0.5, 0.09), (1830.0, 0.35, 0.07), (2710.0, 0.25, 0.05), (420.0, 0.6, 0.06)]:
		add(x, sine(f, n, 0.0, d), 0, g)
	add(x, [v * math.exp(-i / RATE / 0.01) for i, v in enumerate(noise(n))], 0, 0.6)
	add(x, _sweep(samples(0.16), lambda t: 1600.0 * math.exp(-t / 0.05) + 250.0, lambda t: math.exp(-t / 0.06)), samples(0.02), 0.45)
	return _crush(x, 4, 5)


SOUNDS = {"hiss": hiss, "valve": valve, "water": water, "splash": splash,
	"laser_charge": laser_charge, "laser_hum": laser_hum, "laser_zap": laser_zap, "hoop": hoop, "rotor": rotor, "tile": tile,
	"rumble": rumble, "holo_step": holo_step, "holo_hum": holo_hum, "holo_hit": holo_hit, "fart": fart, "gulp": gulp, "flush": flush,
	"sell_1": lambda: _sell(1), "sell_2": lambda: _sell(2), "sell_3": lambda: _sell(3), "sell_4": lambda: _sell(4),
	"sell_5": lambda: _sell(5), "market_news": market_news}
