class_name ControlBatch
extends RefCounted
## Décor fixe en lots : tous les pavés d'un même matériau ne font qu'un MultiMesh (un cube unité étiré par instance),
## tous les écrans des bureaux un autre. Une centaine de bureaux ne coûte ainsi que quelques passes de dessin, et le
## lot, une fois rempli, sert à toutes les salles (ControlKit).

var _boxes := {}  # matériau -> Array[Transform3D]
var _screens: Array[Transform3D] = []
var _data: Array[Color] = []
var _made: Array[Array] = []  # [MultiMesh, matériau]


## Pavé de côtés size, au point pos, dans le repère at (un meuble, posé et tourné).
func box(mat: Material, size: Vector3, pos: Vector3, at := Transform3D.IDENTITY, tilt := Basis.IDENTITY) -> void:
	if not _boxes.has(mat):
		_boxes[mat] = []
	_boxes[mat].append(at * Transform3D(tilt * Basis.from_scale(size), pos))


## Écran de size m, face vers -z du repère at (vers la gaine) ; lying : posé à plat, face au plafond (clavier).
func screen(kind: ControlShaders.Kind, size: Vector2, pos: Vector3, at: Transform3D, rng: RandomNumberGenerator, lying := false) -> void:
	var turn := Basis(Vector3.UP, PI)
	if lying:
		turn = turn * Basis(Vector3.RIGHT, -PI / 2)
	_screens.append(at * Transform3D(turn * Basis.from_scale(Vector3(size.x, size.y, 1.0)), pos))
	_data.append(Color(kind / 8.0, rng.randf(), rng.randf(), rng.randf()))


## Fige le lot : ses MultiMesh, une fois pour toutes ; monitor : matériau des écrans.
func bake(monitor: Material) -> ControlBatch:
	for mat in _boxes:
		var mm := multimesh(Shapes.box(Vector3.ONE), _boxes[mat].size())
		for k in mm.instance_count:
			mm.set_instance_transform(k, _boxes[mat][k])
		_made.append([mm, mat])
	if not _screens.is_empty():
		var quad := QuadMesh.new()
		var mm := multimesh(quad, _screens.size(), false, true)
		for k in mm.instance_count:
			mm.set_instance_transform(k, _screens[k])
			mm.set_instance_custom_data(k, _data[k])
		_made.append([mm, monitor])
	_boxes.clear()
	_screens.clear()
	_data.clear()
	return self


## Accroche le lot sous parent.
func show(parent: Node3D) -> void:
	for m in _made:
		parent.add_child(instance(m[0], m[1]))


static func multimesh(mesh: Mesh, count: int, colors := false, custom := false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = count
	return mm


static func instance(mm: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.layers = MineFloor.DARK
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Pavé seul, sans collision, sur le calque de l'étage de maintenance : ce qui bouge.
static func part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position = pos
	mi.layers = MineFloor.DARK
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
