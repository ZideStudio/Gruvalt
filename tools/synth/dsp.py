"""Briques de synthèse sans dépendance : notes, tables d'ondes à bande limitée, filtre, bruit, fichiers WAV.

Tout est en listes de flottants à 44,1 kHz : lent, mais l'outil tourne hors du jeu. Hasard à graine fixe : deux rendus
donnent les mêmes fichiers.
"""

import array
import math
import random
import wave

RATE = 44100
TABLE = 2048  # échantillons d'une période, dans les tables d'ondes
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
rng = random.Random(7)
_saws = {}


def midi(name: str) -> int:
	"""« D#5 » -> 75 (do4 = 60)."""
	n = NAMES[name[0]]
	i = 1
	while name[i] in "#b":
		n += 1 if name[i] == "#" else -1
		i += 1
	return n + 12 * (int(name[i:]) + 1)


def hz(m: float) -> float:
	return 440.0 * 2.0 ** ((m - 69.0) / 12.0)


def samples(sec: float) -> int:
	return max(1, int(sec * RATE))


def saw_table(f: float) -> list:
	"""Dent de scie à bande limitée pour la fréquence f : une table par demi-octave, harmoniques sous 18 kHz (pas de
	repliement, le son reste net dans l'aigu)."""
	band = max(0, int(2.0 * math.log2(max(f, 20.0) / 20.0)))
	t = _saws.get(band)
	if t is None:
		top = 20.0 * 2.0 ** ((band + 1) / 2.0)
		t = [0.0] * TABLE
		for k in range(1, max(1, int(18000.0 / top)) + 1):
			a = (2.0 / math.pi) * (1.0 if k % 2 else -1.0) / k
			w = 2.0 * math.pi * k / TABLE
			c, s = math.cos(w), math.sin(w)
			x, y = 1.0, 0.0  # rotation : pas de sinus par échantillon
			for i in range(TABLE):
				t[i] += a * y
				x, y = x * c - y * s, x * s + y * c
		t.append(t[0])
		_saws[band] = t
	return t


def saw(f: float, n: int, phase: float = 0.0) -> list:
	t = saw_table(f)
	inc = f * TABLE / RATE
	p = (phase % 1.0) * TABLE
	out = [0.0] * n
	for i in range(n):
		j = int(p)
		v = t[j]
		out[i] = v + (t[j + 1] - v) * (p - j)
		p += inc
		if p >= TABLE:
			p -= TABLE
	return out


def sine(f: float, n: int, phase: float = 0.0, decay: float = 0.0) -> list:
	"""Sinus par récurrence (deux multiplications par échantillon) ; decay : constante de temps (s) d'une décroissance
	exponentielle, 0 : aucune."""
	w = 2.0 * math.pi * f / RATE
	r = math.exp(-1.0 / (decay * RATE)) if decay > 0.0 else 1.0
	c = 2.0 * r * math.cos(w)
	r2 = r * r
	a = 2.0 * math.pi * phase
	y2 = math.sin(a - 2.0 * w) / r2
	y1 = math.sin(a - w) / r
	out = [0.0] * n
	for i in range(n):
		y = c * y1 - r2 * y2
		out[i] = y
		y2 = y1
		y1 = y
	return out


def noise(n: int) -> list:
	u = rng.uniform
	return [u(-1.0, 1.0) for _ in range(n)]


def svf(x: list, cutoff, q: float = 0.707, mode: str = "lp") -> list:
	"""Filtre à variables d'état (forme TPT) : passe-bas « lp », passe-haut « hp » ou passe-bande « bp » ; cutoff : Hz, ou
	fonction du temps (s) relue tous les 16 échantillons (balayages, enveloppes)."""
	k = 1.0 / q
	moving = callable(cutoff)

	def coefs(fc: float) -> tuple:
		g = math.tan(math.pi * min(max(fc, 10.0), RATE * 0.45) / RATE)
		a1 = 1.0 / (1.0 + g * (g + k))
		return a1, g * a1, g * g * a1

	a1, a2, a3 = coefs(cutoff(0.0) if moving else cutoff)
	ic1 = ic2 = 0.0
	out = [0.0] * len(x)
	lp, hp = mode == "lp", mode == "hp"
	for i, v0 in enumerate(x):
		if moving and i % 16 == 0:
			a1, a2, a3 = coefs(cutoff(i / RATE))
		v3 = v0 - ic2
		v1 = a1 * ic1 + a2 * v3
		v2 = ic2 + a2 * ic1 + a3 * v3
		ic1 = 2.0 * v1 - ic1
		ic2 = 2.0 * v2 - ic2
		out[i] = v2 if lp else (v0 - k * v1 - v2) if hp else v1
	return out


def gain(x: list, g: float) -> list:
	return [v * g for v in x]


def envelope(x: list, attack: float, release: float, hold: float = -1.0) -> list:
	"""Montée linéaire (attack, s), puis tenue jusqu'à hold (s ; -1 : jusqu'au bout moins release), puis descente
	exponentielle (release : constante de temps)."""
	n = len(x)
	a = max(1, samples(attack))
	h = n if hold < 0.0 else min(n, samples(hold))
	r = math.exp(-1.0 / max(1.0, release * RATE))
	out = [0.0] * n
	e = 1.0
	for i, v in enumerate(x):
		if i < a:
			out[i] = v * i / a
		elif i < h:
			out[i] = v
		else:
			e *= r
			out[i] = v * e
	return out


def add(dst: list, src: list, at: int, g: float = 1.0) -> None:
	"""Ajoute src (multiplié par g) à dst à partir de l'échantillon at, sans déborder."""
	start = max(0, at)
	end = min(len(dst), at + len(src))
	if end > start:
		dst[start:end] = [a + b * g for a, b in zip(dst[start:end], src[start - at:end - at])]


def pan(p: float) -> tuple:
	"""Gains gauche, droite à puissance constante (p de -1 à 1)."""
	a = (p + 1.0) * math.pi / 4.0
	return math.cos(a), math.sin(a)


def peak(chans: list) -> float:
	return max(max(abs(v) for v in ch) for ch in chans) or 1.0


def rms(chans: list, floor: float = 1e-3) -> float:
	"""Efficace des passages qui sonnent (les silences ne baissent pas la mesure)."""
	total, count = 0.0, 0
	for ch in chans:
		for v in ch:
			if abs(v) > floor:
				total += v * v
				count += 1
	return math.sqrt(total / count) if count else 1.0


def seamless(x: list, fade: float) -> list:
	"""Boucle sans couture : la fin se fond dans le début (fade, s), le fichier rendu est plus court d'autant."""
	f = samples(fade)
	n = len(x) - f
	out = x[:n]
	for i in range(f):
		u = i / f
		out[i] = x[i] * u + x[n + i] * (1.0 - u)
	return out


def write(path: str, chans: list, g: float = 1.0) -> None:
	"""WAV 16 bits, seulement les blocs fmt et data (sans métadonnées : l'import de Godot les refuse)."""
	n = len(chans[0])
	nc = len(chans)
	data = array.array("h", bytes(2 * n * nc))
	for c, ch in enumerate(chans):
		data[c::nc] = array.array("h", (int(max(-1.0, min(1.0, v * g)) * 32767.0) for v in ch[:n]))
	with wave.open(path, "wb") as f:
		f.setnchannels(nc)
		f.setsampwidth(2)
		f.setframerate(RATE)
		f.writeframes(data.tobytes())
