class_name Toilet
extends StaticBody3D
## Toilettes de cellule en inox : cuvette creuse avec de l'eau au fond, réservoir contre le mur, et une lunette
## qui se relève (E). Origine = au sol contre le mur, cuvette vers +z local.

const SCALE := 2.0

var vis := Node3D.new()  # tout le visuel, à l'échelle SCALE
var lid := Node3D.new()  # charnière à l'arrière de la cuvette
var is_open := false


func setup(w: MineFloor) -> void:
	vis.scale = Vector3.ONE * SCALE
	add_child(vis)
	var steel := w.surface("steel", Color(0.6, 0.62, 0.65))
	_part(Vector3(0.3, 0.3, 0.36), Vector3(0, 0.15, 0.32), steel)  # pied
	# Cuvette : quatre bords autour d'un creux, eau au fond.
	_part(Vector3(0.42, 0.12, 0.05), Vector3(0, 0.36, 0.545), steel)
	_part(Vector3(0.42, 0.12, 0.05), Vector3(0, 0.36, 0.145), steel)
	for s in [-1, 1]:
		_part(Vector3(0.05, 0.12, 0.36), Vector3(s * 0.185, 0.36, 0.345), steel)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.32, 0.46, 0.55, 0.75)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.metallic = 0.3
	water.roughness = 0.05
	var surface := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.32, 0.35)
	surface.mesh = plane
	surface.material_override = water
	surface.position = Vector3(0, 0.33, 0.345)
	vis.add_child(surface)
	_part(Vector3(0.42, 0.42, 0.14), Vector3(0, 0.63, 0.07), steel)  # réservoir
	# Lunette relevable.
	lid.position = Vector3(0, 0.43, 0.15)
	vis.add_child(lid)
	var board := MeshInstance3D.new()
	board.mesh = Shapes.rounded_box(Vector3(0.42, 0.025, 0.42))
	board.material_override = w.surface("fabric", Color(0.86, 0.85, 0.82))
	board.position = Vector3(0, 0.0125, 0.21)
	lid.add_child(board)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.44, 0.84, 0.6) * SCALE
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, 0.42, 0.3) * SCALE
	add_child(col)


func _part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rounded_box(size)
	mi.material_override = mat
	mi.position = pos
	vis.add_child(mi)


## E : relève ou rabat la lunette.
func interact() -> void:
	is_open = not is_open
	GameState.journal.record("prop", "toilet")
	create_tween().tween_property(lid, "rotation:x", -1.45 if is_open else 0.0, 0.35).set_trans(Tween.TRANS_QUAD)


func hint() -> String:
	return tr("CLOSE_LID") if is_open else tr("LIFT_LID")
