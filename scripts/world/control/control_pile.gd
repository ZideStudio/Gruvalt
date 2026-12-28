class_name ControlPile
extends Node3D
## Trappe fermée de l'extracteur, vue du dessus, et les blocs qui y attendent d'être lâchés : la même structure que
## la grille de l'étage du dessous (Economy.heights), à la même taille (SCALE). Les derniers
## blocs n'y sont encore qu'en hologramme (le plan) : le convoyeur (ControlBelt) les livre rangée par rangée (place).
## Étage de boss : son bloc, le même que celui du combat (BossBlock.statue), tant qu'il n'est pas battu.

const SCALE := 1.0
const PLATE := 0.1  # dessus des battants (m)
const NUBS := 2  # pépites par face visible

var left := 0  # blocs encore en hologramme
var _blocks: MultiMesh
var _nubs: MultiMesh
var _ghosts: MultiMesh
var _order: Array[Vector3] = []  # places des blocs à venir, dans l'ordre de livraison
var _solid := 0
var _nub_ends: Array[int] = []  # pépites affichées une fois le bloc à venir n° k posé
var _giant: BossBlock


func setup(kit: ControlKit, f: int, boss: bool) -> void:
	position.y = PLATE
	scale = Vector3.ONE * SCALE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(f)
	if boss:
		if not GameState.boss_beaten(f):
			_giant = BossBlock.statue(self, kit.w, f)
		return
	var n := Economy.grid_size(f)
	var hmap := Economy.heights(f)
	var cells: Array[Vector3i] = []
	for s in Blocks.MAX_H:
		for i in n * n:
			if int(hmap[i]) > s:
				cells.append(Vector3i(i % n, s, i / n))
	left = clampi(cells.size() - n, 0, n * 5)
	var solid := {}
	for k in cells.size() - left:
		solid[cells[k]] = true
	var spots: Array[Transform3D] = []
	var tones: Array[Color] = []
	var nubs: Array[Transform3D] = []
	var tints: Array[Color] = []
	for k in cells.size():
		var c := cells[k]
		var coming := k >= cells.size() - left
		var open := []  # faces visibles (numéros de Blocks.model)
		for face in [[0, Vector3i.LEFT], [1, Vector3i.RIGHT], [3, Vector3i.UP], [4, Vector3i.FORWARD], [5, Vector3i.BACK]]:
			if not solid.has(c + face[1]):
				open.append(face[0])
		if open.is_empty() and not coming:
			continue  # enfermé de toutes parts
		var at := Vector3(c.x - (n - 1) / 2.0, c.y + 0.5, c.z - (n - 1) / 2.0)
		var m := Economy.roll_material(f, rng)
		var tone := ArtStyle.rock_shade(m)
		spots.append(Transform3D(Basis(), at))
		tones.append(Color(tone, tone, tone))
		for face in open:
			for q in NUBS:
				nubs.append(nub(at, face, rng))
				tints.append(Economy.color(m))
		if coming:
			_order.append(at)
			_nub_ends.append(nubs.size())
		else:
			_solid = nubs.size()
	_blocks = ControlBatch.multimesh(kit.w.cube(1.0), spots.size(), true)
	for k in spots.size():
		_blocks.set_instance_transform(k, spots[k])
		_blocks.set_instance_color(k, tones[k])
	_nubs = ControlBatch.multimesh(kit.w.cube(MineFloor.NUB), nubs.size(), true)
	for k in nubs.size():
		_nubs.set_instance_transform(k, nubs[k])
		_nubs.set_instance_color(k, tints[k])
	_ghosts = ControlBatch.multimesh(Shapes.box(Vector3.ONE * 0.96), left)
	for k in left:  # le prochain livré est le dernier de la liste : visible_instance_count le retire
		_ghosts.set_instance_transform(left - 1 - k, Transform3D(Basis(), _order[k]))
	_nubs.visible_instance_count = _solid
	_blocks.visible_instance_count = spots.size() - left
	add_child(ControlBatch.instance(_blocks, kit.rock))
	add_child(ControlBatch.instance(_nubs, kit.nub_mat))
	if left > 0:
		add_child(ControlBatch.instance(_ghosts, kit.ghost))


## Pose les count blocs suivants ; renvoie leurs places (repère de l'étage de monitoring).
func place(count: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k in mini(count, left):
		out.append(position + _order[_order.size() - left] * SCALE)
		_nubs.visible_instance_count = _nub_ends[_order.size() - left]
		left -= 1
	_blocks.visible_instance_count = _blocks.instance_count - left
	_ghosts.visible_instance_count = left
	return out


## Pépite à demi sortie de la face face (numéros de Blocks.model) du bloc centré en at.
static func nub(at: Vector3, face: int, rng: RandomNumberGenerator) -> Transform3D:
	var axis := floori(face / 2.0)
	var p := Vector3.ZERO
	p[axis] = (0.5 - rng.randf() * MineFloor.NUB * 0.4) * (1.0 if face % 2 == 1 else -1.0)
	p[(axis + 1) % 3] = rng.randf_range(-0.45, 0.45)
	p[(axis + 2) % 3] = rng.randf_range(-0.45, 0.45)
	return Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU), at + p)


## La salle passe en vue, ou en sort : le bloc du boss s'anime ; battu, il n'est plus là.
func wake(on: bool, f: int) -> void:
	if _giant:
		_giant.visible = not GameState.boss_beaten(f)
		_giant.pose(on and _giant.visible)
