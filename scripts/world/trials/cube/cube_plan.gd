class_name CubePlan
extends RefCounted
## Modèle de « Reproduisez le cube » (CubeTrial), données pures : les cases de la structure (Vector3i, y vers le haut)
## et celles à casser (holes), tirées au hasard de l'épreuve (la même pour tous en épreuve commune).
## Niveau 1 : mur plat de 5 × 3, un bloc d'épaisseur ; niveau 2 : le même, deux blocs d'épaisseur ; niveau 3 : cube
## de 3. Seules les faces de côté se taillent (le dessus est au-dessus des yeux), jamais l'intérieur ; deep cases du
## rang de derrière, chacune derrière un trou au milieu d'une face (on la voit par le trou ; dans le mur épais : un trou
## qui traverse).

const SIZES := [Vector3i(5, 3, 1), Vector3i(5, 3, 2), Vector3i(3, 3, 3)]

var size := Vector3i.ONE
var cells: Array[Vector3i] = []
var holes := {}  ## case à casser -> true


static func make(level: int, count: int, deep: int, share: TrialShare) -> CubePlan:
	var p := CubePlan.new()
	p.size = SIZES[clampi(level, 1, 3) - 1]
	for y in p.size.y:
		for z in p.size.z:
			for x in p.size.x:
				p.cells.append(Vector3i(x, y, z))
	var outer := p.cells.filter(p.side)
	share.mix(outer)
	var shallow := maxi(count - deep, 1)
	for c in outer.slice(0, mini(shallow, outer.size() - 1)):
		p.holes[c] = true
	var inner := []  # derrière un trou au milieu d'une face : la case du rang suivant
	for c: Vector3i in p.holes:
		var n := p._inward(c)
		if n != Vector3i(-1, -1, -1) and not p.holes.has(n) and not inner.has(n):
			inner.append(n)
	share.mix(inner)
	for c in inner.slice(0, deep):
		p.holes[c] = true
	return p


## Case du bord, visible de côté (mur : toutes).
func side(c: Vector3i) -> bool:
	return size.z == 1 or c.x == 0 or c.z == 0 or c.x == size.x - 1 or c.z == size.z - 1


## Centre de la case c dans le repère de la structure (au sol, centrée en x et z), au pied du bloc.
func at(c: Vector3i) -> Vector3:
	return Vector3(c.x - (size.x - 1) / 2.0, c.y, c.z - (size.z - 1) / 2.0) * MineFloor.CELL


## La case juste derrière c, si c est au milieu d'une seule face ; sinon (-1, -1, -1).
func _inward(c: Vector3i) -> Vector3i:
	var faces := []
	if c.x == 0:
		faces.append(Vector3i(1, 0, 0))
	if c.x == size.x - 1:
		faces.append(Vector3i(-1, 0, 0))
	if c.z == 0:
		faces.append(Vector3i(0, 0, 1))
	if c.z == size.z - 1:
		faces.append(Vector3i(0, 0, -1))
	return c + faces[0] if faces.size() == 1 and size.z > 1 else Vector3i(-1, -1, -1)
