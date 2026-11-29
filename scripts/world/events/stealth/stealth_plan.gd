class_name StealthPlan
extends RefCounted
## Chemin garanti de l'infiltration : les taches des caméras sont simulées (le point qu'elles balaient) sur une grille
## d'un mètre, par pas de STEP secondes, pendant HORIZON secondes. Une case est passable si elle reste libre au moins
## PASS secondes d'affilée ; un bloc est faisable si une case voisine, atteignable du départ par des cases passables,
## reste libre assez longtemps pour le casser (need). Possible, mais serré.

const CELL := 1.0
const STEP := 0.25
const HORIZON := 24.0
const PASS := 1.0

var _covered := {}  # case (Vector2i) -> PackedByteArray : 1 à chaque pas où une tache la couvre
var _windows := {}  # case couverte -> sa plus longue fenêtre libre (s), calculée une fois
var _steps := 0


func _init(cams: Array, half: float) -> void:
	_steps = int(HORIZON / STEP)
	for c in cams:
		var sc := c as SweepCam
		var span := int(ceil(sc.radius / CELL)) + 1
		for k in _steps:
			var f := sc.target(k * STEP)
			var at := _cell(f)
			for dx in range(-span, span + 1):
				for dz in range(-span, span + 1):
					var cell := at + Vector2i(dx, dz)
					var center := Vector2((cell.x + 0.5) * CELL, (cell.y + 0.5) * CELL)
					if center.distance_to(Vector2(f.x, f.z)) < sc.radius + 0.5:
						var row: PackedByteArray = _covered.get(cell, PackedByteArray())
						if row.is_empty():
							row.resize(_steps)
						row[k] = 1
						_covered[cell] = row  # un tableau compact se copie : on le range de nouveau
	for cell in _covered:
		var row: PackedByteArray = _covered[cell]
		var best := 0
		var run := 0
		for k in _steps:
			run = run + 1 if row[k] == 0 else 0
			best = maxi(best, run)
		_windows[cell] = best * STEP


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


## Plus longue fenêtre libre de la case (s).
func window(cell: Vector2i) -> float:
	return _windows.get(cell, HORIZON)


## Rangs des blocs (positions au sol) qu'on ne peut pas casser à temps depuis start, avec need secondes sur place.
func failing(blocks: Array, start: Vector3, need: float, half: float) -> Array[int]:
	var solid := {}
	for p in blocks:
		solid[_cell(p)] = true
	var lim := int(half / CELL) - 1
	var seen := {_cell(start): true}
	var queue: Array[Vector2i] = [_cell(start)]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or solid.has(n) or absi(n.x) > lim or absi(n.y) > lim or window(n) < PASS:
				continue
			seen[n] = true
			queue.append(n)
	var out: Array[int] = []
	for i in blocks.size():
		var at := _cell(blocks[i])
		var ok := false
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var n := at + Vector2i(dx, dz)
				if (dx != 0 or dz != 0) and seen.has(n) and window(n) >= need:
					ok = true
		if not ok:
			out.append(i)
	return out
