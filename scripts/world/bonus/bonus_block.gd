class_name BonusBlock
extends RefCounted
## Bloc bonus (Bonuses) : un bloc de la dalle comme les autres (même roche, mêmes coups), presque noir, dont les pépites
## sont des étoiles plates de la couleur des bonus. Elles ne sont que du décor : le bloc cassé, elles tournent autour du
## joueur puis s'envolent (BonusStars), rien à ramasser. Pour les autres joueurs, un bloc ordinaire de l'étage.

const TONE := 0.045  # éclat de sa roche (linéaire ; une autre : autour de 1, ArtStyle.rock_shade)
const STAR := 0.2  # rayon d'une étoile (m), plus grande qu'une pépite : elle se lit de loin
const THICK := 0.06
const SIDES: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
const EYE := 2  # couches à hauteur d'yeux


## Un bloc de la dalle au hasard, enseveli ou non.
static func anywhere(b: Blocks) -> Vector2i:
	var all: Array[Vector2i] = []
	for i in b.field.cells.size():
		for s in b.layers(i):
			all.append(Vector2i(i, s))
	return all.pick_random() if not all.is_empty() else Bonuses.NONE


## Le bloc le plus près du joueur, à hauteur d'yeux, dont une face libre est tournée vers lui (le premier bonus).
static func front(b: Blocks) -> Vector2i:
	var eye := b.w.level.to_local(b.w.player.global_position)
	var best := Bonuses.NONE
	var near := INF
	for i in b.field.cells.size():
		for s in mini(b.layers(i), EYE):
			for d in SIDES:
				if _height(b, i, d) > s:
					continue
				var to := eye - b.cell_center(i) - Vector3(d) * MineFloor.CELL / 2.0
				var far := Vector2(to.x, to.z).length() - s * 0.5  # à distance égale, plutôt le plus haut
				if to.dot(Vector3(d)) > 0.0 and far < near:
					near = far
					best = Vector2i(i, s)
	return best if best != Bonuses.NONE else anywhere(b)


## Blocs empilés sur la case voisine de i du côté d (0 hors de la grille).
static func _height(b: Blocks, i: int, d: Vector3i) -> int:
	var n := b.field.size
	var x := i % n + d.x
	var z := floori(float(i) / n) + d.z
	return b.layers(z * n + x) if x >= 0 and x < n and z >= 0 and z < n else 0


## Étoile : faces lumineuses, tranche plus sombre qui en montre l'épaisseur.
static func mesh(w: MineFloor) -> ArrayMesh:
	var star := Shapes.star(STAR, THICK)
	star.surface_set_material(0, w.material(Bonuses.COLOR, true))
	star.surface_set_material(1, w.material(Bonuses.COLOR.darkened(0.5)))
	return star


## Le bloc body, tout juste construit (Blocks._block_body), devient le bloc bonus.
static func dress(w: MineFloor, body: Node3D) -> void:
	var vis: Node3D = body.get_child(0)
	(vis.get_meta("rock") as MeshInstance3D).set_instance_shader_parameter("tone", TONE)
	body.set_meta("shade", TONE)
	var at := []
	for n in body.get_meta("loot"):
		at.append(n[1])
	body.set_meta("loot", [])
	body.set_meta("bonus", at)
	var half := MineFloor.CELL / 2.0
	for mmi: MultiMeshInstance3D in vis.find_children("*", "MultiMeshInstance3D", false, false):
		mmi.multimesh.mesh = mesh(w)
		mmi.material_override = null  # ceux de l'étoile
		for k in mmi.multimesh.instance_count:
			var p: Vector3 = at[k]
			var axis := p.abs().max_axis_index()
			var out := Vector3.ZERO
			out[axis] = signf(p[axis])
			p = (p * (half - STAR * 1.1) / half) * (Vector3.ONE - out.abs()) + out * (half + THICK * 0.4)  # entière sur sa face
			var side := Vector3.UP if axis != Vector3.AXIS_Y else Vector3.RIGHT
			var turn := Basis(side.cross(out), side, out) * Basis(Vector3.BACK, w.rng.randf_range(-0.5, 0.5))
			mmi.multimesh.set_instance_transform(k, Transform3D(turn, p))


## Étoiles du bloc qui casse, où elles sont (repère du monde) : BonusStars les emmène.
static func stars(body: Node3D) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for mmi: MultiMeshInstance3D in body.get_child(0).find_children("*", "MultiMeshInstance3D", false, false):
		for k in mmi.multimesh.instance_count:
			out.append((mmi.global_transform * mmi.multimesh.get_instance_transform(k)).orthonormalized())
	return out
