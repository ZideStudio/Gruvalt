class_name FlyingBot
extends Node3D
## Le Roombot volant : la maquette des robots ramasseurs (RoombotModel), agrandie pour porter le joueur, avec quatre
## bras et leurs hélices qui tournent, antenne verte, bourdon des rotors en boucle. Sans collision : l'épreuve le
## place sous les pieds du joueur, qu'elle fait voler (Player.drive).

const SCALE := 1.5
const TOP := 0.67  # dessus du couvercle, là où se tient le joueur (m)
const ARM := 1.0  # bout des bras
const SPIN := 42.0  # hélices (rad/s)
const NUGGETS := Color(0.85, 0.55, 0.25)

var w: MineFloor
var model := RoombotModel.new()
var rotors: Array[Node3D] = []
var _buzz: AudioStreamPlayer3D


func build(world: MineFloor) -> void:
	w = world
	model.scale = Vector3.ONE * SCALE
	add_child(model)
	model.setup(w, w.material(NUGGETS))
	rotors = wings(self, w.material(Color(0.12, 0.12, 0.13)), w.material(Color(0.28, 0.29, 0.31)))
	_buzz = w.sfx.loop("synth_rotor", global_position, -9.0)


## Quatre bras et leurs hélices sur parent (aussi l'hologramme d'un joueur en vol, HologramBot) ; renvoie les rotors,
## à faire tourner.
static func wings(parent: Node3D, dark: Material, blade: Material) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for k in 4:
		var a := k * TAU / 4.0 + PI / 4.0
		var d := Vector3(cos(a), 0.0, sin(a))
		var arm := MeshInstance3D.new()
		arm.mesh = Shapes.box(Vector3(ARM, 0.06, 0.09))
		arm.material_override = dark
		arm.position = d * (ARM / 2.0) + Vector3.UP * 0.25
		arm.rotation.y = -a
		parent.add_child(arm)
		var rotor := Node3D.new()
		rotor.position = d * ARM + Vector3.UP * 0.33
		parent.add_child(rotor)
		var hub := MeshInstance3D.new()
		hub.mesh = Shapes.box(Vector3(0.12, 0.1, 0.12))
		hub.material_override = dark
		rotor.add_child(hub)
		for b in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = Shapes.box(Vector3(0.62, 0.015, 0.08))
			mi.material_override = blade
			mi.rotation.y = b * PI / 2.0 + randf_range(-0.05, 0.05)
			mi.position.y = 0.05
			rotor.add_child(mi)
		out.append(rotor)
	return out


func _process(delta: float) -> void:
	for i in rotors.size():
		rotors[i].rotation.y += SPIN * delta * (1.0 if i % 2 == 0 else -1.0)
	model.light(false, false, delta)
	if is_instance_valid(_buzz):
		_buzz.global_position = global_position


## Remonte jusque dans le caisson de l'extracteur (inside), en rapetissant pour passer la bouche, et ne disparaît
## qu'une fois dans son ombre.
func leave(inside: Vector3) -> void:
	var t := create_tween().set_parallel()
	t.tween_property(self, "global_position", inside, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "scale", Vector3.ONE * 0.45, 1.2).set_delay(0.3)
	t.chain().tween_callback(hide)


func _exit_tree() -> void:
	if w:
		w.sfx.stop_loop(_buzz)
