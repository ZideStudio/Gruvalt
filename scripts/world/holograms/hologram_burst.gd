class_name HologramBurst
extends MultiMeshInstance3D
## Hologramme (Hologram) qui vole en éclats quand son joueur perd l'épreuve commune (Pose.out) : son corps se défait
## d'un coup en cubes de toutes tailles, projetés à l'opposé de son axe, qui retombent, rebondissent sur le sol, puis
## rétrécissent et s'éteignent. À sa teinte, comme les pixels de HologramTransfer.

const COUNT := 170
const LIFE := 1.6  ## s
const FADE := 0.6  ## s, fin de vie : les éclats rétrécissent
const SCALE := Vector2(0.7, 3.4)  ## côté d'un éclat, en pixels de l'hologramme (HologramShader.PIXEL)
const PUSH := Vector2(1.2, 4.2)  ## m/s vers l'extérieur
const LIFT := Vector2(0.4, 3.6)  ## m/s vers le haut
const GRAVITY := 9.0
const BOUNCE := 0.38  ## vitesse gardée au rebond

var _w: MineFloor
var _rig: HologramRig
var _t := -1.0  ## temps depuis l'éclatement ; négatif : à l'arrêt
var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _spin := PackedVector3Array()  ## axe × vitesse de rotation (rad/s)
var _size := PackedFloat32Array()
var _late := PackedFloat32Array()  ## s de vie en moins, pour qu'ils ne s'éteignent pas tous ensemble


func setup(world: MineFloor, rig: HologramRig, c: Color) -> void:
	_w = world
	_rig = rig
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = world.cube(HologramShader.PIXEL)
	multimesh.instance_count = COUNT
	material_override = HologramShader.pixels(c)
	visible = false
	_at.resize(COUNT)
	_speed.resize(COUNT)
	_spin.resize(COUNT)
	_size.resize(COUNT)
	_late.resize(COUNT)


func tint(c: Color) -> void:
	material_override.set_shader_parameter("tint", c)


## Éclate, du corps tel qu'il se tient ; center : son milieu (global).
func start(center: Vector3) -> void:
	_t = 0.0
	for i in COUNT:
		var spot := _rig.spot()
		var at := (spot[0] as Node3D).to_global(spot[1])
		var out := Vector3(at.x - center.x, 0.0, at.z - center.z).normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7))
		_at[i] = at
		_speed[i] = out * randf_range(PUSH.x, PUSH.y) + Vector3.UP * randf_range(LIFT.x, LIFT.y)
		_spin[i] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 9.0
		_size[i] = lerpf(SCALE.x, SCALE.y, pow(randf(), 2.5))  # surtout des petits
		_late[i] = randf() * 0.5
	global_transform = Transform3D.IDENTITY
	visible = true
	step(0.0)


func running() -> bool:
	return _t >= 0.0


## Une image ; s'arrête quand le dernier éclat s'est éteint.
func step(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if _t > LIFE or not is_instance_valid(_w.level):
		_t = -1.0
		visible = false
		return
	var ground := _w.level.global_position.y
	for i in COUNT:
		var half := _size[i] * HologramShader.PIXEL / 2.0
		var v := _speed[i]
		v.y -= GRAVITY * delta
		var at := _at[i] + v * delta
		if at.y < ground + half and v.y < 0.0:
			at.y = ground + half
			v = Vector3(v.x * 0.6, -v.y * BOUNCE, v.z * 0.6)
			_spin[i] *= 0.5
		_at[i] = at
		_speed[i] = v
		var left := clampf((LIFE - _late[i] - _t) / FADE, 0.0, 1.0)
		var turn := Basis.from_euler(_spin[i] * _t)
		multimesh.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * _size[i] * left), at))
		multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0.9 * left))
