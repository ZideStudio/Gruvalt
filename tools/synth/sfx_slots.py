"""Bruitages de la machine à sous (sounds/synth/slot_<nom>.wav, mono), d'après les vraies, à levier et à sonnerie : cliquet et
butée du levier, pièce dans la goulotte, rouleaux qui ronronnent, cliquettent et claquent à l'arrêt, sonnerie à marteau,
carillon à lames en do majeur, pièces qui tombent dans le bac en tôle. Les gains battent au rythme des lumières (BEAT,
celui de scripts/world/slots/slot_show.gd). Chaque son a son propre hasard : il ne dépend pas de l'ordre de rendu.
Aucun ne s'arrête net : chaque pièce a la place de s'éteindre d'elle-même, la salle la prolonge (_hall), puis un fondu.
"""

import math
import random

from dsp import RATE, add, envelope, hz, midi, samples, saw, seamless, sine, svf

BEAT = 0.34  # s d'un temps
GONG = (1.0, 2.83, 5.43, 8.77)  # modes d'une cloche de sonnerie (calotte d'acier)
BAR = (1.0, 2.76, 5.4)  # lame de carillon
COIN = (1.0, 1.73, 2.33, 3.91)  # pièce (disque libre)


def _noise(r: random.Random, n: int) -> list:
	return [r.uniform(-1.0, 1.0) for _ in range(n)]


def _burst(r: random.Random, sec: float, decay: float, f: float, q: float = 0.7, mode: str = "bp") -> list:
	"""Choc : bouffée de bruit filtré qui s'éteint en decay s."""
	x = svf(_noise(r, samples(sec)), f, q, mode)
	return [v * math.exp(-i / RATE / decay) for i, v in enumerate(x)]


def _ring(n: int, partials: list) -> list:
	"""Métal frappé : partiels (Hz, volume, extinction en s), en phase au choc."""
	x = [0.0] * n
	for f, g, d in partials:
		if f < 17000.0:
			add(x, sine(f, min(n, samples(d * 7.0)), 0.0, d), 0, g)
	return x


def _fade(x: list, sec: float) -> list:
	"""Fondu de sortie, en cosinus, sur les sec dernières secondes."""
	n = min(len(x), samples(sec))
	start = len(x) - n
	return x[:start] + [v * (0.5 + 0.5 * math.cos(math.pi * i / n)) for i, v in enumerate(x[start:])]


def _thump(sec: float, f0: float, f1: float, decay: float) -> list:
	"""Coup sourd d'une masse : sinus qui tombe de f0 à f1."""
	out, ph = [], 0.0
	for i in range(samples(sec)):
		t = i / RATE
		ph += 2.0 * math.pi * (f1 + (f0 - f1) * math.exp(-t / 0.012)) / RATE
		out.append(math.sin(ph) * math.exp(-t / decay))
	return out


def _case(x: list, g: float = 0.3) -> list:
	"""La caisse de tôle et de bois autour du mécanisme : premiers échos très courts et résonance creuse."""
	out = list(x) + [0.0] * samples(0.05)
	hollow = svf(out, 330.0, 2.2, "bp")
	for ms, k in ((3.1, 1.0), (5.9, -0.7), (9.7, 0.5), (15.3, -0.3)):
		add(out, x, samples(ms / 1000.0), g * k)
	add(out, hollow, 0, g)
	return out


def _hall(x: list, wet: float, tail: float = 1.0) -> list:
	"""Salle carrelée autour : réverbération (six peignes amortis, deux passe-tout) qui prolonge le son de tail s, où il
	s'éteint peu à peu."""
	src = _fade(x, 0.06) + [0.0] * samples(tail)
	acc = [0.0] * len(src)
	for ms, fb in ((29.7, 0.83), (33.1, 0.81), (37.1, 0.79), (41.1, 0.77), (43.7, 0.76), (47.9, 0.74)):
		d = samples(ms / 1000.0)
		buf, low, p = [0.0] * d, 0.0, 0
		for i, v in enumerate(src):
			y = buf[p]
			low += 0.4 * (y - low)  # les aigus meurent d'abord
			buf[p] = v + low * fb
			p = p + 1 if p + 1 < d else 0
			acc[i] += y
	for ms in (5.0, 1.7):
		d = samples(ms / 1000.0)
		buf, p = [0.0] * d, 0
		for i, v in enumerate(acc):
			y = buf[p]
			buf[p] = v + 0.6 * y
			acc[i] = y - 0.6 * buf[p]
			p = p + 1 if p + 1 < d else 0
	return _fade([a + wet * 0.21 * b for a, b in zip(src, acc)], tail * 0.7)


def _glue(x: list, drive: float) -> list:
	"""Saturation douce : les chocs rentrent dans la masse, l'ensemble gagne en niveau."""
	top = max(abs(v) for v in x) or 1.0
	return [math.tanh(v / top * drive) for v in x]


# Mécanisme.

def notch() -> list:
	"""Cran du cliquet : le doigt d'acier retombe entre deux dents."""
	r = random.Random(21)
	x = _ring(samples(0.14), [(1930.0, 0.6, 0.011), (3260.0, 0.5, 0.008), (5150.0, 0.35, 0.006), (760.0, 0.2, 0.018)])
	add(x, _burst(r, 0.02, 0.002, 4200.0, 0.8), 0, 0.9)
	add(x, _thump(0.06, 260.0, 170.0, 0.012), 0, 0.25)
	add(x, _burst(r, 0.02, 0.0015, 3000.0, 0.8), samples(0.011), 0.35)  # le doigt rebondit
	return _hall(_case(x, 0.25), 0.16, 0.45)


def lever() -> list:
	"""Bas de course : le levier cogne sa butée, puis le mécanisme se déclenche et libère les rouleaux."""
	r = random.Random(22)
	x = [0.0] * samples(1.0)
	add(x, _thump(0.4, 150.0, 72.0, 0.065), 0, 0.6)
	add(x, _ring(samples(0.7), [(287.0, 0.4, 0.095), (506.0, 0.35, 0.07), (811.0, 0.28, 0.052), (1290.0, 0.2, 0.036), (2140.0, 0.12, 0.022)]), 0)
	add(x, _burst(r, 0.08, 0.012, 2400.0, 0.6, "lp"), 0, 1.2)
	at = samples(0.075)
	add(x, _ring(samples(0.4), [(612.0, 0.3, 0.05), (1127.0, 0.3, 0.038), (1873.0, 0.25, 0.026), (3010.0, 0.18, 0.017)]), at)
	add(x, _burst(r, 0.05, 0.006, 2800.0, 0.8), at, 0.7)
	add(x, _thump(0.2, 190.0, 120.0, 0.035), at, 0.5)
	n = samples(0.85)  # ressort relâché, qui vibre
	twang = [math.sin(2.0 * math.pi * (212.0 * i / RATE + 0.9 * math.sin(2.0 * math.pi * 31.0 * i / RATE))) * math.exp(-i / RATE / 0.15) for i in range(n)]
	add(x, twang, at, 0.16)
	return _hall(_case(x), 0.24, 0.9)


def back() -> list:
	"""Levier relâché : le ressort le remonte, il claque sur sa butée haute et tremble un peu."""
	r = random.Random(23)
	x = [0.0] * samples(0.85)
	n = samples(0.17)
	air = svf(_noise(r, n), lambda t: 500.0 + 5200.0 * t, 1.1, "bp")
	add(x, [v * (i / n) ** 1.5 for i, v in enumerate(air)], 0, 0.22)
	coil = [math.sin(2.0 * math.pi * (150.0 + 380.0 * i / RATE) * i / RATE) * math.sin(math.pi * i / n) * (0.6 + 0.4 * math.sin(2.0 * math.pi * 74.0 * i / RATE)) for i in range(n)]
	add(x, coil, 0, 0.13)
	for at, g in ((0.165, 1.0), (0.245, 0.35), (0.3, 0.14)):
		k = samples(at)
		add(x, _thump(0.22, 175.0, 98.0, 0.036), k, 0.45 * g)
		add(x, _ring(samples(0.45), [(431.0, 0.35, 0.062), (742.0, 0.3, 0.044), (1383.0, 0.2, 0.026), (2590.0, 0.1, 0.014)]), k, g)
		add(x, _burst(r, 0.04, 0.005, 2200.0, 0.7), k, 0.9 * g)
	return _hall(_case(x), 0.24, 0.9)


def jam() -> list:
	"""Levier bloqué : un choc mat, court ; quelque chose tient bon, et la caisse le renvoie à peine."""
	r = random.Random(24)
	x = [0.0] * samples(0.4)
	for at, g in ((0.0, 1.0), (0.043, 0.4)):
		k = samples(at)
		add(x, _thump(0.12, 165.0, 104.0, 0.026), k, 0.5 * g)
		add(x, _ring(samples(0.25), [(338.0, 0.6, 0.03), (577.0, 0.55, 0.021), (934.0, 0.45, 0.014), (1480.0, 0.25, 0.01)]), k, g)
		add(x, _burst(r, 0.05, 0.007, 2600.0, 0.7, "lp"), k, g)
	return _hall(_case(x, 0.2), 0.2, 0.7)


def motor() -> list:
	"""Rouleaux lancés (boucle) : moteur à 50 Hz, engrenages, souffle des bandes qui passent. Périodes entières."""
	r = random.Random(25)
	sec = 1.5
	n = samples(sec)
	x = [0.0] * n
	for f, g in ((100.0, 0.16), (200.0, 0.2), (300.0, 0.16)):
		add(x, sine(f, n), 0, g)
	whine = [a * (0.7 + 0.3 * b) for a, b in zip(sine(418.0, n), sine(12.0, n))]
	add(x, whine, 0, 0.16)
	add(x, sine(836.0, n), 0, 0.06)
	roll = seamless(svf(_noise(r, n + samples(0.25)), 760.0, 0.9, "bp"), 0.25)
	add(x, [v * (0.65 + 0.35 * b) for v, b in zip(roll, sine(24.0, n))], 0, 1.0)
	teeth = seamless(svf(_noise(r, n + samples(0.25)), 1900.0, 1.0, "bp"), 0.25)
	add(x, [v * (0.6 + 0.4 * b) for v, b in zip(teeth, sine(36.0, n))], 0, 0.4)
	hush = seamless(svf(_noise(r, n + samples(0.25)), 3800.0, 0.7, "hp"), 0.25)
	add(x, hush, 0, 0.08)
	return x


def tick() -> list:
	"""Un symbole passe : la languette du rouleau, plastique contre métal."""
	r = random.Random(26)
	x = _ring(samples(0.05), [(1240.0, 0.5, 0.004), (2530.0, 0.4, 0.003), (4080.0, 0.2, 0.002), (430.0, 0.12, 0.007)])
	add(x, _burst(r, 0.012, 0.0012, 3400.0, 0.7), 0, 0.8)
	return _hall(_case(x, 0.08), 0.1, 0.12)  # court : jusqu'à vingt-huit par seconde


def stop(k: int) -> list:
	"""Arrêt du rouleau k (0 à 2) : le bras du frein tombe dans l'encoche, la caisse résonne ; un peu plus haut à chaque
	rouleau, comme sur les vraies où les trois masses diffèrent."""
	r = random.Random(27 + k)
	p = (1.0, 1.09, 1.19)[k]
	x = [0.0] * samples(0.7)
	for at, g in ((0.0, 1.0), (0.052, 0.3)):
		s = samples(at)
		add(x, _thump(0.32, 210.0 * p, 108.0 * p, 0.052), s, 0.5 * g)
		add(x, _ring(samples(0.6), [(392.0 * p, 0.55, 0.08), (671.0 * p, 0.55, 0.056), (1068.0 * p, 0.5, 0.039),
			(1742.0 * p, 0.4, 0.024), (2950.0 * p, 0.25, 0.014)]), s, g)
		add(x, _burst(r, 0.05, 0.006, 2100.0 * p, 0.7), s, 1.5 * g)
	return _hall(_glue(_case(x, 0.35), 1.6), 0.28, 0.9)


# Pièces, sonnerie, carillon.

def _coin(r: random.Random, damp: float = 1.0) -> list:
	"""Une pièce qui tombe sur les autres : tintement clair et bref, tôle dessous, parfois un rebond."""
	f = r.uniform(3300.0, 5000.0)
	d = r.uniform(0.035, 0.09) * damp
	n = samples(0.1 + 5.0 * d)
	x = [0.0] * (n + samples(0.07))
	hit = _ring(n, [(f * m * r.uniform(0.985, 1.015), g, d * k) for m, g, k in zip(COIN, (1.0, 0.7, 0.5, 0.25), (1.0, 0.75, 0.55, 0.35))])
	add(hit, _ring(samples(0.15), [(q * r.uniform(0.9, 1.1), g, 0.022) for q, g in ((590.0, 0.32), (960.0, 0.28), (1530.0, 0.22))]), 0)
	add(hit, _burst(r, 0.01, 0.001, 6000.0, 0.7), 0, 0.8)
	add(x, hit, 0)
	if r.random() < 0.45:
		add(x, hit, samples(r.uniform(0.028, 0.065)), 0.35)
	return _fade(x, 0.05)


def _coins(dst: list, seed: int, start: float, end: float, rate, g: float) -> None:
	"""Pièces qui pleuvent dans le bac de start à end (s) ; rate(u) : pièces par seconde, u de 0 à 1."""
	r = random.Random(seed)
	pool = [_coin(r) for _ in range(18)]
	t = start
	while t < end:
		add(dst, r.choice(pool), samples(t), g * r.uniform(0.35, 1.0))
		t += r.expovariate(rate((t - start) / (end - start)))


def _gong(f: float, long: float = 1.0) -> list:
	"""Un coup de marteau sur la cloche : modes d'une calotte d'acier, chacun dédoublé (elle n'est jamais parfaite : ça bat) ;
	long : durée de sa résonance (1 : celle d'une sonnerie)."""
	partials = []
	for m, g, d in zip(GONG, (1.0, 0.55, 0.3, 0.12), (0.5, 0.3, 0.13, 0.05)):
		partials += [(f * m, g * 0.6, d * long), (f * m * 1.0042, g * 0.4, d * 0.9 * long)]
	x = _ring(samples(2.4 * long), partials)
	add(x, _burst(random.Random(31), 0.008, 0.0012, 5200.0, 0.7), 0, 0.5)
	return _fade(x, 0.5 * long)


def _alarm(dst: list, seed: int, start: float, end: float, notes: tuple, g: float) -> None:
	"""Sonnerie électrique : le marteau frappe cinq fois par temps, d'une cloche à l'autre à chaque temps."""
	r = random.Random(seed)
	bells = [_gong(f) for f in notes]
	k = 0
	while start + k * BEAT / 5.0 < end:
		add(dst, bells[k // 5 % len(bells)], samples(start + k * BEAT / 5.0 + r.uniform(-0.002, 0.002)), g * r.uniform(0.75, 1.0))
		k += 1


def _chime(note: str, sec: float = 0.55) -> list:
	"""Lame de carillon frappée par un plongeur, comme dans les machines électromécaniques."""
	f = hz(midi(note))
	x = _ring(samples(sec * 2.5), [(f * m, g, sec * d) for m, g, d in zip(BAR, (1.0, 0.32, 0.12), (0.5, 0.16, 0.05))])
	add(x, sine(f * 2.0, len(x), 0.0, sec * 0.25), 0, 0.18)
	add(x, _burst(random.Random(32), 0.006, 0.0015, 2600.0, 0.8), 0, 0.25)
	return x


def _run(dst: list, notes: list, start: float, step: float, g: float) -> None:
	"""Suite de notes de carillon, une par step (s) ; « - » : silence."""
	made = {}
	for i, note in enumerate(notes):
		if note != "-":
			if note not in made:
				made[note] = _chime(note)
			add(dst, made[note], samples(start + i * step), g)


def _brass(notes: tuple, sec: float, release: float = 0.05) -> list:
	"""Accord de cuivres tenu sec s, puis relâché (release : constante de temps) : dents de scie désaccordées, filtre qui s'ouvre
	à l'attaque."""
	n = samples(sec + 5.0 * release)
	x = [0.0] * n
	for note in notes:
		f = hz(midi(note))
		for cents, ph in ((-5.0, 0.0), (4.0, 0.37)):
			add(x, saw(f * 2.0 ** (cents / 1200.0), n, ph), 0, 0.5 / len(notes))
	y = svf(x, lambda t: 700.0 + 3000.0 * min(1.0, t / 0.05) * math.exp(-t / 0.5), 0.9)
	return _fade(envelope(y, 0.018, release, sec), release)


# Gains.

def coin() -> list:
	"""La mise : une pièce glisse dans la goulotte, y rebondit de plus en plus vite, puis le monnayeur la compte."""
	r = random.Random(41)
	x = [0.0] * samples(1.2)
	slide = svf(_noise(r, samples(0.3)), 5200.0, 1.6, "bp")
	add(x, [v * math.sin(math.pi * i / len(slide)) for i, v in enumerate(slide)], 0, 0.1)
	for at, g in ((0.0, 0.9), (0.085, 0.65), (0.15, 0.5), (0.198, 0.4), (0.232, 0.3)):
		add(x, _coin(r, 1.7), samples(at), g)
	k = samples(0.31)
	add(x, _ring(samples(0.3), [(845.0, 0.4, 0.034), (1520.0, 0.35, 0.023), (2480.0, 0.2, 0.014)]), k, 0.8)
	add(x, _thump(0.15, 230.0, 150.0, 0.024), k, 0.7)
	add(x, _burst(r, 0.03, 0.004, 2600.0, 0.8), k, 0.5)
	return _hall(_case(x, 0.2), 0.28, 0.9)


def win() -> list:
	"""Petit gain : « ding, ding », une cloche par temps, puis quelques pièces."""
	x = [0.0] * samples(BEAT + 3.0)
	add(x, _gong(hz(midi("G6"))), 0, 0.55)
	add(x, _gong(hz(midi("C7")), 1.25), samples(BEAT), 0.55)
	_run(x, ["C5", "E5", "G5", "C6"], 0.0, BEAT / 2.0, 0.35)
	r = random.Random(42)
	for at, g in ((2.0, 0.5), (2.2, 0.35), (2.36, 0.45), (2.62, 0.3), (2.95, 0.25)):
		add(x, _coin(r), samples(BEAT * at), g)
	return _hall(_glue(x, 1.4), 0.35)


def big() -> list:
	"""Gros gain, douze temps : la sonnerie part, le carillon monte l'accord de do de plus en plus haut, les pièces tombent
	dans le bac ; accord final sur le dernier temps, qu'on laisse sonner."""
	x = [0.0] * samples(BEAT * 11 + 3.2)
	_alarm(x, 43, 0.0, BEAT * 8, (hz(midi("G6")),), 0.13)
	steps = []
	for low in (("C5", "E5", "G5"), ("E5", "G5", "C6"), ("G5", "C6", "E6"), ("C6", "E6", "G6")):
		steps += [low[0], low[1], low[2], low[1]] * 2
	steps += ["F5", "A5", "C6", "A5", "G5", "B5", "D6", "B5", "C6", "E6", "G6", "E6"]
	_run(x, steps, 0.0, BEAT / 4.0, 0.34)
	for k, notes in enumerate((("C4", "G4"), ("C4", "G4"), ("E4", "C5"), ("E4", "C5"), ("G4", "E5"), ("G4", "E5"), ("C5", "G5"), ("C5", "G5"),
			("F4", "C5"), ("G4", "D5"), ("C5", "E5"))):
		add(x, _brass(notes, BEAT * 0.8), samples(BEAT * k), 0.3)
	_coins(x, 44, BEAT * 1.5, BEAT * 11.3, lambda u: 9.0 + 15.0 * math.sin(math.pi * u), 0.44)
	_coins(x, 49, BEAT * 11.4, BEAT * 14.5, lambda u: 9.0 - 6.0 * u, 0.26)  # les dernières
	add(x, _brass(("C4", "G4", "C5", "E5", "G5"), BEAT * 1.2, 0.32), samples(BEAT * 11), 0.55)
	for note in ("C6", "E6", "G6", "C7"):
		add(x, _chime(note, 1.2), samples(BEAT * 11), 0.3)
	add(x, _gong(hz(midi("C7")), 1.3), samples(BEAT * 11), 0.3)
	return _hall(_glue(x, 1.7), 0.35, 1.2)


def jackpot() -> list:
	"""Gros lot, vingt-quatre temps : deux cloches qui sonnent sans arrêt, fanfare (do, fa, sol, do), carillon qui court deux
	octaves, et une cascade de pièces qui grossit jusqu'à l'accord final, puis se tarit pendant qu'il s'éteint."""
	x = [0.0] * samples(BEAT * 23 + 4.2)
	_alarm(x, 45, 0.0, BEAT * 23, (hz(midi("G6")), hz(midi("C7"))), 0.12)
	bars = [("C", ("C5", "E5", "G5", "C6", "E6", "G6")), ("C", ("E5", "G5", "C6", "E6", "G6", "C7")), ("F", ("F5", "A5", "C6", "F6", "A6", "C7")),
		("G", ("G5", "B5", "D6", "G6", "B6", "D7")), ("C", ("C5", "E5", "G5", "C6", "E6", "G6")), ("C", ("G5", "C6", "E6", "G6", "C7", "E7"))]
	for k, (_, arp) in enumerate(bars):
		order = [0, 1, 2, 3, 4, 5, 4, 3, 2, 3, 4, 5, 4, 3, 2, 1] if k < 5 else [0, 1, 2, 3, 4, 5, 3, 4, 5, 3, 4, 5]
		_run(x, [arp[i] for i in order], BEAT * 4 * k, BEAT / 4.0, 0.26)
	# Fanfare : temps de départ, durée (temps), accord.
	for at, long, notes in ((0, 0.45, ("G4", "C5")), (0.5, 0.45, ("G4", "C5")), (1, 0.9, ("C5", "E5")), (2, 1.8, ("E4", "C5", "G5")),
			(4, 0.45, ("G4", "C5")), (4.5, 0.45, ("G4", "C5")), (5, 0.9, ("C5", "E5")), (6, 1.8, ("G4", "E5", "C6")),
			(8, 0.45, ("A4", "C5")), (8.5, 0.45, ("A4", "C5")), (9, 0.9, ("C5", "F5")), (10, 1.8, ("F4", "C5", "A5")),
			(12, 0.45, ("B4", "D5")), (12.5, 0.45, ("B4", "D5")), (13, 0.9, ("D5", "G5")), (14, 1.8, ("G4", "D5", "B5")),
			(16, 2.8, ("C4", "G4", "E5", "C6")), (19, 0.45, ("G4", "E5")), (19.5, 0.45, ("A4", "F5")), (20, 1.4, ("B4", "G5")),
			(21.5, 1.4, ("D5", "B5"))):
		add(x, _brass(notes, BEAT * long), samples(BEAT * at), 0.5)
	add(x, _brass(("C4", "G4", "C5", "E5", "C6"), BEAT * 2.0, 0.45), samples(BEAT * 23), 0.5)
	for k in range(24):  # une basse à chaque temps
		add(x, _brass((("C3",), ("C3",), ("F3",), ("G3",), ("C3",), ("C3",))[k // 4], BEAT * 0.6), samples(BEAT * k), 0.34)
	_coins(x, 46, BEAT * 2, BEAT * 23.6, lambda u: 8.0 + 30.0 * u, 0.42)
	_coins(x, 50, BEAT * 23.6, BEAT * 26.0, lambda u: 26.0 - 16.0 * u, 0.32)
	_coins(x, 51, BEAT * 26.0, BEAT * 31.0, lambda u: 9.0 - 7.0 * u, 0.2)
	for note in ("C6", "E6", "G6", "C7", "E7"):
		add(x, _chime(note, 1.5), samples(BEAT * 23), 0.28)
	return _hall(_glue(x, 1.9), 0.35, 1.3)


# Surchauffe.

def hot() -> list:
	"""Surchauffe : le relais saute, tout redescend en une demi-seconde, la vapeur s'échappe, le métal craque en refroidissant."""
	r = random.Random(47)
	x = [0.0] * samples(3.4)
	add(x, _ring(samples(0.2), [(905.0, 0.5, 0.018), (1610.0, 0.4, 0.013), (2740.0, 0.25, 0.008)]), 0, 0.8)
	add(x, _thump(0.15, 220.0, 95.0, 0.04), 0, 0.6)
	add(x, _burst(r, 0.03, 0.004, 3000.0, 0.7), 0, 0.7)
	n = samples(0.75)
	ph, down = 0.0, []
	for i in range(n):  # moteur et transformateur qui se vident
		t = i / RATE
		ph += (38.0 + 330.0 * math.exp(-t / 0.2)) / RATE
		down.append((math.sin(2.0 * math.pi * ph) + 0.4 * math.sin(4.0 * math.pi * ph) + 0.2 * math.sin(6.0 * math.pi * ph)) * (1.0 - i / n) ** 1.5)
	add(x, down, samples(0.015), 0.22)
	n = samples(3.3)
	steam = svf(svf(_noise(r, n), 2300.0, 0.8, "hp"), lambda t: 11000.0 - 2600.0 * t, 0.7)
	spit = svf(_noise(r, n), 19.0, 0.7)
	top = max(abs(v) for v in spit) or 1.0
	for i, v in enumerate(steam):
		t = i / RATE
		steam[i] = v * min(1.0, t / 0.05) * math.exp(-t / 0.75) * (1.0 - i / n) * (0.7 + 0.3 * spit[i] / top)
	add(x, steam, samples(0.06), 1.1)
	for at, f, g in ((0.92, 2350.0, 0.16), (1.17, 2810.0, 0.1), (1.62, 2540.0, 0.07), (2.35, 2230.0, 0.04)):
		add(x, _ring(samples(0.2), [(f, 1.0, 0.024), (f * 1.62, 0.5, 0.015), (f * 2.4, 0.3, 0.008)]), samples(at), g)
	return _hall(x, 0.25, 0.8)


def ready() -> list:
	"""La machine se rallume, seul signe qu'elle a refroidi : toute la salle doit l'entendre et la reconnaître. Le relais colle, le
	transformateur monte, quatre notes de carillon grimpent l'accord de do, puis deux coups de cloche, « ding, ding », plus
	hauts et plus serrés que ceux d'un petit gain, et sans pièces."""
	r = random.Random(48)
	x = [0.0] * samples(BEAT * 2 + 2.6)
	add(x, _ring(samples(0.15), [(980.0, 0.5, 0.014), (1720.0, 0.4, 0.01), (2900.0, 0.2, 0.006)]), 0, 0.6)
	add(x, _thump(0.1, 240.0, 130.0, 0.025), 0, 0.6)
	add(x, _burst(r, 0.02, 0.003, 3200.0, 0.7), 0, 0.5)
	n = samples(0.5)
	hum = [(a + 0.5 * b) * math.sin(math.pi * i / n) for i, (a, b) in enumerate(zip(sine(100.0, n), sine(200.0, n)))]
	add(x, hum, 0, 0.12)
	_run(x, ["C6", "E6", "G6", "C7"], 0.12, BEAT / 4.0, 0.5)
	for k in range(2):
		add(x, _gong(hz(midi("E7")), 1.4), samples(0.12 + BEAT * (1.0 + k / 2.0)), 0.5)
	return _hall(_glue(x, 1.6), 0.35)


SOUNDS = {"slot_notch": notch, "slot_lever": lever, "slot_return": back, "slot_jam": jam, "slot_motor": motor, "slot_tick": tick,
	"slot_stop_1": lambda: stop(0), "slot_stop_2": lambda: stop(1), "slot_stop_3": lambda: stop(2), "slot_coin": coin,
	"slot_win": win, "slot_big": big, "slot_jackpot": jackpot, "slot_hot": hot, "slot_ready": ready}
