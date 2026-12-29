"""Bruitages des épreuves et des hologrammes, tous synthétisés (sounds/synth/<nom>.wav, mono) : détecteur, gaz, inondation, lasers, vol.
Tri, sortie au 0 et machine à sous : sfx_sort.py, sfx_death.py, sfx_slots.py.
Les boucles se referment sans couture (seamless) ou durent un nombre entier de périodes.
"""

import math
import random

import sfx_death
import sfx_slots
import sfx_sort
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


def _peak1(x: list) -> list:
	top = max(abs(v) for v in x) or 1.0
	return [v / top for v in x]


def rumble() -> list:
	"""Ventre qui gargouille, reconnaissable d'emblée : grondement rauque (train d'impulsions irrégulier, comme une voix
	éraillée) qui enfle en montant puis retombe, dans deux résonances qui s'ouvrent puis se ferment (« grrooOOoww ») ;
	glouglous liquides qui remontent ou plongent sur sa fin ; petit couinement qui plonge pour finir."""
	r = random.Random(11)  # propre au son : ne dépend pas de l'ordre de rendu
	sec, end = 1.9, 1.3
	n = samples(sec)
	x = [0.0] * n
	t, drift = 0.0, 0.0
	while t < end:
		u = t / end
		f = max(35.0, 55.0 + 60.0 * math.sin(math.pi * u ** 0.75) + drift)
		drift = 0.85 * drift + r.uniform(-6.0, 6.0)  # hauteur qui tremble
		env = min(1.0, u / 0.35) ** 1.5 * min(1.0, (1.0 - u) / 0.25)
		if r.random() > 0.08:  # quelques impulsions manquent : grain mouillé
			amp = env * r.uniform(0.4, 1.0)
			i0 = samples(t)
			m = samples(1.0 / f)
			for j in range(min(m, n - i0)):
				x[i0 + j] += amp * math.exp(-j / (m * 0.18))
		t += 1.0 / f
	x = svf(x, 30.0, 0.7, "hp")  # impulsions toutes positives : sans continu
	f1 = lambda t: 280.0 + 260.0 * math.sin(math.pi * min(1.0, t / end))
	f2 = lambda t: 720.0 + 320.0 * math.sin(math.pi * min(1.0, t / end))
	a, b, body = svf(x, f1, 5.0, "bp"), svf(x, f2, 6.0, "bp"), svf(x, 160.0, 0.9)
	growl = _peak1([p + 0.35 * q + 0.5 * c for p, q, c in zip(_peak1(a), _peak1(b), _peak1(body))])
	out = [v * 0.9 for v in growl]
	# Glouglous : bulles brèves, la plupart montent, deux plongent.
	at = 0.8
	for k in range(8):
		d = r.uniform(0.04, 0.08)
		f0 = r.uniform(170.0, 330.0)
		up = k not in (3, 6)
		b = _sweep(samples(d), lambda t, f0=f0, d=d, up=up: f0 * (1.0 + 2.5 * t / d if up else 1.6 - 0.7 * t / d),
			lambda t, d=d: min(1.0, t / 0.004) * math.exp(-t / (d * 0.45)))
		add(out, b, samples(at), r.uniform(0.35, 0.65))
		at += r.uniform(0.05, 0.12)
	# Couinement qui plonge, vibré.
	d = 0.3
	sq = _sweep(samples(d), lambda t: 520.0 - 220.0 * t / d + 15.0 * math.sin(2.0 * math.pi * 11.0 * t),
		lambda t: math.sin(math.pi * t / d) ** 2)
	sq = [v + 0.3 * v * v for v in sq]  # un peu de deuxième harmonique : plus nasal
	add(out, sq, samples(1.5), 0.22)
	return envelope(out, 0.01, 0.1)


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


def terminal_news() -> list:
	"""Nouveauté au terminal : même timbre que le cours du marché (market_news), mais deux notes qui sautent d'une
	quinte puis reviennent d'une tierce, comme un carillon d'ordinateur : on ne les confond pas."""
	n = samples(0.6)
	x = [0.0] * n
	for k, f in enumerate((1047.0, 1568.0, 1319.0)):
		add(x, sine(f, n, 0.0, 0.12), samples(0.1 * k), 0.5)
		add(x, sine(f * 2.0, n, 0.0, 0.05), samples(0.1 * k), 0.15)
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
	"""Pas d'un hologramme : tintement de métal inharmonique (partiels de barre, modulé à 1310 Hz) et petite décharge
	qui plonge, hachés en tranches de 7 ms répétées ou étouffées, puis numérisés à grain changeant : un pas brouillé
	de projection, pas un vrai pas (joué bas)."""
	n = samples(0.2)
	r = random.Random(3)  # hachage propre au son : ne dépend pas de l'ordre de rendu
	x = sine(120.0, n, 0.0, 0.02)
	for f, g, d in [(540.0, 0.5, 0.07), (1490.0, 0.35, 0.05), (2390.0, 0.25, 0.035), (3770.0, 0.12, 0.025)]:
		add(x, sine(f, n, 0.0, d), 0, g)
	x = [v * (0.55 + 0.45 * m) for v, m in zip(x, sine(1310.0, n))]
	add(x, [v * math.exp(-i / RATE / 0.006) for i, v in enumerate(svf(noise(n), 3200.0, 1.6, "bp"))], 0, 0.35)
	add(x, _sweep(samples(0.06), lambda t: 2400.0 * math.exp(-t / 0.03) + 700.0, lambda t: math.exp(-t / 0.025)), samples(0.012), 0.2)
	k = samples(0.007)
	for s in range(2 * k, n - k, k):
		roll = r.random()
		if roll < 0.3:
			x[s:s + k] = x[s - k:s]  # bégaiement
		elif roll < 0.42:
			x[s:s + k] = [v * 0.15 for v in x[s:s + k]]  # trou
	q = 2 ** 4
	out = [0.0] * n
	v = 0.0
	hold = 3
	for i, s in enumerate(x):
		if i % k == 0:
			hold = r.choice((2, 3, 5, 8))
		if i % hold == 0:
			v = round(s * q) / q
		out[i] = v
	return envelope(out, 0.001, 0.04)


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


def holo_burst() -> list:
	"""Un hologramme vole en éclats (son joueur a perdu l'épreuve) : décharge qui plonge, bris de verre numérisé, puis les
	éclats qui tintent en retombant, de plus en plus rares."""
	n = samples(1.3)
	r = random.Random(17)
	x = [v * 0.8 * math.exp(-i / RATE / 0.07) for i, v in enumerate(svf(noise(n), lambda t: 6500.0 * math.exp(-t / 0.12) + 900.0, 1.1, "bp"))]
	add(x, _sweep(samples(0.35), lambda t: 1900.0 * math.exp(-t / 0.08) + 90.0, lambda t: math.exp(-t / 0.12)), 0, 0.7)
	add(x, sine(70.0, samples(0.3), 0.0, 0.08), 0, 0.6)
	for _ in range(34):
		at = 0.04 + 0.95 * r.random() ** 1.7
		f = r.uniform(1500.0, 5200.0)
		add(x, sine(f, samples(0.09), 0.0, 0.018), samples(at), r.uniform(0.08, 0.3) * (1.1 - at))
		add(x, sine(f * 2.76, samples(0.05), 0.0, 0.01), samples(at), 0.08)
	return envelope(_crush(x, 3, 6), 0.001, 0.3)


def _bonus(notes: tuple, step: float, sec: float, rise: bool) -> list:
	"""Arpège de cloches sur un souffle filtré qui monte (début d'un bonus) ou qui retombe (sa fin)."""
	n = samples(sec)
	swell = 0.35 if rise else 0.25
	x = svf(noise(n), lambda t: 400.0 + 5200.0 * (min(1.0, t / swell) if rise else max(0.0, 1.0 - t / swell)), 1.2, "bp")
	x = [v * 0.35 * min(1.0, i / samples(0.03)) * math.exp(-i / RATE / swell) for i, v in enumerate(x)]
	for k, f in enumerate(notes):
		for h, g, d in [(1.0, 0.5, 0.22), (2.0, 0.22, 0.12), (3.01, 0.1, 0.06)]:
			add(x, sine(f * h, n, 0.0, d), samples(step * k), g)
	return envelope(x, 0.003, 0.15)


def bonus_start() -> list:
	"""Bloc bonus cassé : accord majeur égrené vers l'aigu, très vif."""
	return _bonus((659.0, 831.0, 988.0, 1319.0, 1976.0), 0.055, 1.0, True)


def bonus_tick() -> list:
	"""Une des trois dernières secondes d'un bonus : deux cloches sèches."""
	n = samples(0.22)
	x = sine(1319.0, n, 0.0, 0.05)
	add(x, sine(1976.0, n, 0.0, 0.03), 0, 0.4)
	return envelope(x, 0.002, 0.05)


def _bonus_star(k: int) -> list:
	"""Une étoile du bloc bonus arrive près du joueur : clochette brève, d'une note plus haute à chacune (k, 0 à 4)."""
	f = (1319.0, 1480.0, 1661.0, 1976.0, 2217.0)[k]
	n = samples(0.28)
	x = sine(f, n, 0.0, 0.07)
	add(x, sine(f * 2.0, n, 0.0, 0.035), 0, 0.35)
	add(x, sine(f * 3.01, n, 0.0, 0.015), 0, 0.2)
	return envelope(x, 0.002, 0.08)


def bonus_spin() -> list:
	"""Les étoiles tournent autour du joueur : scintillement doux qui enfle et bat au rythme du tour."""
	n = samples(1.75)
	r = random.Random(11)
	x = [v * 0.12 for v in svf(noise(n), lambda t: 2600.0 + 1400.0 * math.sin(t * 7.5), 3.0, "bp")]
	for _ in range(26):
		add(x, sine(r.choice((2637.0, 2960.0, 3322.0, 3951.0)), samples(0.2), 0.0, 0.05), samples(r.uniform(0.1, 1.5)), r.uniform(0.08, 0.2))
	return envelope([v * min(1.0, i / RATE / 0.7) for i, v in enumerate(x)], 0.01, 0.2)


def bonus_rise() -> list:
	"""Les étoiles s'envolent : souffle et sifflet qui montent d'un trait."""
	n = samples(0.6)
	x = svf(noise(n), lambda t: 500.0 + 9000.0 * (t / 0.6) ** 2, 1.6, "bp")
	x = [v * 0.5 * math.sin(math.pi * min(1.0, i / n)) for i, v in enumerate(x)]
	add(x, _sweep(n, lambda t: 660.0 * 4.0 ** (t / 0.5), lambda t: 0.6 * math.sin(math.pi * min(1.0, t / 0.6)) ** 2), 0, 0.5)
	return envelope(x, 0.005, 0.15)


def bonus_end() -> list:
	"""Fin d'un bonus : le même accord qui redescend, plus court."""
	return _bonus((1319.0, 988.0, 659.0), 0.09, 0.8, False)


SOUNDS = {"bonus_start": bonus_start, "bonus_tick": bonus_tick, "bonus_end": bonus_end, "bonus_spin": bonus_spin, "bonus_rise": bonus_rise,
	**{"bonus_star_%d" % (k + 1): (lambda k=k: _bonus_star(k)) for k in range(5)}, "hiss": hiss, "valve": valve, "water": water, "splash": splash,
	"laser_charge": laser_charge, "laser_hum": laser_hum, "laser_zap": laser_zap, "hoop": hoop, "rotor": rotor, "tile": tile,
	"rumble": rumble, "holo_step": holo_step, "holo_hit": holo_hit, "holo_burst": holo_burst, "fart": fart, "gulp": gulp, "flush": flush,
	"sell_1": lambda: _sell(1), "sell_2": lambda: _sell(2), "sell_3": lambda: _sell(3), "sell_4": lambda: _sell(4),
	"sell_5": lambda: _sell(5), "market_news": market_news,
	"terminal_news": terminal_news}
SOUNDS.update(sfx_sort.SOUNDS)
SOUNDS.update(sfx_death.SOUNDS)
SOUNDS.update(sfx_slots.SOUNDS)
