class_name Pickaxe
extends Node3D
## Pioche en main : un manche et une tête à la couleur de la pioche forgée, sur un pivot qui bascule vers l'avant
## pendant le coup.

const REST := -0.2
const AT := Vector3(0.35, -0.35, -0.5)  # place dans la vue, devant la caméra

var w: MineFloor
var _head := MeshInstance3D.new()


func build(world: MineFloor) -> void:
	w = world
	position = AT
	rotation.x = REST
	var handle := MeshInstance3D.new()
	handle.mesh = Shapes.rounded_box(Vector3(0.04, 0.5, 0.04))
	handle.position.y = 0.15
	handle.material_override = w.material(Color(0.35, 0.24, 0.13))
	add_child(handle)
	_head.mesh = Shapes.rounded_box(Vector3(0.05, 0.06, 0.4))
	_head.position = Vector3(0, 0.38, -0.08)
	add_child(_head)
	refresh()


## Tête à la couleur de la pioche forgée (achat au terminal, console).
func refresh() -> void:
	_head.material_override = w.material(Color.html(Economy.pickaxe(GameState.pickaxe).color))
	if is_inside_tree():  # icônes de la pioche : même tête
		get_tree().call_group("pickaxe_icons", "queue_redraw")


func swing() -> void:
	var t := create_tween()
	t.tween_property(self, "rotation:x", -1.4, 0.07)
	t.tween_property(self, "rotation:x", REST, 0.18)
