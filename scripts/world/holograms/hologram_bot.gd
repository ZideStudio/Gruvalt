class_name HologramBot
extends Node3D
## Roombot sous un hologramme (Hologram) quand un robot le porte (Pose.riding) : la maquette (RoombotModel) dans le monde
## de sa projection (HologramView), à la couleur de l'hologramme, qui apparaît et s'en va en dissolution de pixels (au
## rythme de Hologram.FADE). Sous ses pieds, tourné vers où il file, brosse qui tourne ; figé à sa dernière place quand
## il en descend. En vol (flying : Roombot volant d'une épreuve commune), agrandi, bras et hélices qui tournent.

const TURN := 6.0  ## 1/s : le robot se tourne vers où il file
const MOVING := 0.15  ## m/s : en deçà, il garde son cap

var _model := RoombotModel.new()
var _mat: ShaderMaterial
var _ride := 0.0
var _last := Vector3.INF
var flying := false
var _wings := Node3D.new()
var _rotors: Array[Node3D] = []


func setup(w: MineFloor, mat: ShaderMaterial) -> void:
	_mat = mat
	add_child(_model)
	_model.setup(w, mat)
	add_child(_wings)
	_rotors = FlyingBot.wings(_wings, mat, mat)
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		g.material_override = mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func tint(c: Color) -> void:
	_mat.set_shader_parameter("tint", c)


## feet : ses pieds (global) ; riding : un robot le porte ; dissolve : celle de son corps.
func step(feet: Vector3, riding: bool, dissolve: float, delta: float) -> void:
	_ride = move_toward(_ride, 1.0 if riding else 0.0, delta / Hologram.FADE)
	visible = _ride > 0.001 and dissolve > 0.001
	_mat.set_shader_parameter("presence", dissolve * _ride)
	if not riding:
		_last = Vector3.INF
		return
	var moved := Vector3.ZERO if _last == Vector3.INF else feet - _last
	_last = feet
	moved.y = 0.0
	var speed := moved.length() / maxf(delta, 0.001)
	var yaw := global_rotation.y
	if speed > MOVING:  # avant : -z
		yaw = lerp_angle(yaw, atan2(-moved.x, -moved.z), 1.0 - exp(-TURN * delta))
	global_transform = Transform3D(Basis(Vector3.UP, yaw), feet - Vector3.UP * (FlyingBot.TOP if flying else Roombot.HEIGHT))
	_model.scale = Vector3.ONE * (FlyingBot.SCALE if flying else 1.0)
	_wings.visible = flying
	if flying:
		for i in _rotors.size():
			_rotors[i].rotation.y += FlyingBot.SPIN * delta * (1.0 if i % 2 == 0 else -1.0)
	_model.roll(delta, speed)
