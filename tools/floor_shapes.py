#!/usr/bin/env python3
"""Cartes de hauteurs des étages (balance.json, « heights » : une chaîne par rangée, un chiffre par case, 0 à 5).

	python3 tools/floor_shapes.py pyramid 9 5     # forme, côté de la grille, hauteur au plus
	python3 tools/floor_shapes.py list            # formes connues

Formes : flat (partout pareil), pyramid (monte vers le centre, par anneaux carrés), diamond (pareil, en losange),
ring (bord haut, centre bas), crater (bord haut, centre vide), cross (rangée et colonne du milieu), checker (damier),
steps (marches d'un bord à l'autre), walls (murs d'une rangée sur deux), towers (quatre tours aux coins, le reste bas).
Le total de blocs s'affiche après la carte : la simulation (balance_sim.py) en tire la durée de l'étage.
"""

import json
import sys

MAX_H = 5  # Blocks.MAX_H


def _clamp(h):
	return max(0, min(MAX_H, int(h)))


def _grid(n, fn):
	return ["".join(str(_clamp(fn(r, c))) for c in range(n)) for r in range(n)]


def _ring(n, r, c):
	"""Anneau carré de la case (0 : le bord)."""
	return min(r, c, n - 1 - r, n - 1 - c)


def flat(n, top):
	return _grid(n, lambda r, c: top)


def pyramid(n, top):
	rings = (n - 1) // 2 or 1
	return _grid(n, lambda r, c: 1 + round((top - 1) * _ring(n, r, c) / rings))


def diamond(n, top):
	mid, span = (n - 1) / 2.0, max(1.0, n - 1)
	return _grid(n, lambda r, c: top - round((top - 1) * (abs(r - mid) + abs(c - mid)) / span * 1.0))


def ring(n, top):
	rings = (n - 1) // 2 or 1
	return _grid(n, lambda r, c: top - round((top - 1) * _ring(n, r, c) / rings))


def crater(n, top):
	return _grid(n, lambda r, c: 0 if _ring(n, r, c) >= max(1, n // 3) else top - _ring(n, r, c))


def cross(n, top):
	mid = n // 2
	return _grid(n, lambda r, c: top if r == mid or c == mid else 1)


def checker(n, top):
	return _grid(n, lambda r, c: top if (r + c) % 2 == 0 else 1)


def steps(n, top):
	return _grid(n, lambda r, c: 1 + (top - 1) * c // max(1, n - 1))


def walls(n, top):
	return _grid(n, lambda r, c: top if r % 2 == 0 else 1)


def towers(n, top):
	k = max(1, n // 4)
	return _grid(n, lambda r, c: top if (r < k or r >= n - k) and (c < k or c >= n - k) else 1)


SHAPES = {f.__name__: f for f in (flat, pyramid, diamond, ring, crater, cross, checker, steps, walls, towers)}


def blocks(rows):
	return sum(int(ch) for row in rows for ch in row)


if __name__ == "__main__":
	if len(sys.argv) < 2 or sys.argv[1] == "list":
		print(", ".join(SHAPES))
		sys.exit(0)
	shape, n, top = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]) if len(sys.argv) > 3 else 3
	rows = SHAPES[shape](n, top)
	print(json.dumps(rows))
	print("\n".join(rows), file=sys.stderr)
	print("%d blocs" % blocks(rows), file=sys.stderr)
