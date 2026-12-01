class_name WaterTap
extends StaticBody3D
## Arrivée d'eau : un tuyau qui sort du sol, monte le long du mur et finit en bec avec un robinet.
## E pour boire (sans effet pour l'instant). Origine = au sol contre le mur, face vers +z local.

const TOP := 1.3  # hauteur du bec


func setup(w: MineFloor) -> void:
	var metal := w.material(Color(0.42, 0.44, 0.47))
	_part(Vector3(0.07, TOP, 0.07), Vector3(0, TOP / 2, 0.07), metal)
	_part(Vector3(0.07, 0.07, 0.22), Vector3(0, TOP, 0.15), metal)
	_part(Vector3(0.05, 0.1, 0.05), Vector3(0, TOP - 0.06, 0.24), metal)
	_part(Vector3(0.12, 0.03, 0.03), Vector3(0, TOP + 0.06, 0.12), w.material(Color(0.7, 0.12, 0.1)))
	_part(Vector3(0.2, 0.06, 0.2), Vector3(0, 0.03, 0.07), w.material(Color(0.2, 0.2, 0.21)))  # bride au sol
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.2, TOP + 0.1, 0.3)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, (TOP + 0.1) / 2, 0.15)
	add_child(col)


func _part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var bm := Shapes.rounded_box(size)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


## E : boire (la soif viendra plus tard).
func interact() -> void:
	GameState.journal.record("prop", "tap")


func hint() -> String:
	return tr("DRINK")
