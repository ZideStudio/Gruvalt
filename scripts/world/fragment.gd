class_name Fragment
extends RigidBody3D
## Fragment de minerai, réutilisé par le pool plafonné de MineFloor.

const LAYER := 4
const SIZE := 0.16

var mat := ""
var value := 0.0
var active := false
var claimed := 0  # dernière frame physique où l'aspirateur du joueur l'a tirée : le collecteur la lui laisse
var pulled := 0  # dernière frame physique où le collecteur de stockage l'a tirée : le collecteur de vente la lui laisse
var mesh := MeshInstance3D.new()

## Maillage et forme communs à toutes les pépites : le rendu peut les regrouper par matériau.
static var _box: BoxMesh
static var _shape: BoxShape3D


func _init() -> void:
	mass = 0.3
	continuous_cd = true
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3.ONE * SIZE
		_shape = BoxShape3D.new()
		_shape.size = Vector3.ONE * SIZE
	mesh.mesh = _box
	add_child(mesh)
	var col := CollisionShape3D.new()
	col.shape = _shape
	add_child(col)
	deactivate()


func activate(m: String, v: float, material: Material, pos: Vector3, vel: Vector3) -> void:
	mat = m
	value = v
	active = true
	mesh.material_override = material
	visible = true
	freeze = false
	collision_layer = LAYER
	collision_mask = 1 | LAYER
	global_position = pos
	linear_velocity = vel
	angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))


## Contour blanc : pépite visée par les gants.
func mark(on: bool) -> void:
	mesh.material_overlay = CelShading.hover() if on else null


func deactivate() -> void:
	active = false
	visible = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	position = Vector3(0, -50, 0)

