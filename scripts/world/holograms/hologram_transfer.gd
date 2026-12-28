class_name HologramTransfer
extends MultiMeshInstance3D
## Transfert d'un hologramme (Hologram) avec la caméra de la salle la plus proche (SecurityCam.lens) : à son départ du
## groupe (ou au nôtre), ses pixels filent du corps vers l'objectif, comme récupérés, pendant qu'il se dissout ; à son
## arrivée, de l'objectif vers son corps, qui se forme à mesure qu'ils arrivent. Des cubes de HologramShader.PIXEL m
## dans notre monde (le corps, lui, vit dans HologramView), partis l'un après l'autre sur SPREAD s, chacun en FLIGHT s :
## ils accélèrent vers l'objectif et y rétrécissent, freinent en rejoignant le corps (un point qui suit ses pivots).

const COUNT := 120
const SPREAD := 0.8  ## s, tous partis (et l'hologramme dissous ou formé)
const FLIGHT := 0.55  ## s, trajet d'un pixel
const ARC := 0.18  ## m, écart au plus de la trajectoire en arc

var _rig: HologramRig
var _cam: SecurityCam
var _out := true  ## vers l'objectif (départ) ; faux : vers le corps (arrivée)
var _t := -1.0  ## temps depuis le départ ; négatif : à l'arrêt
var _flights: Array = []  ## [point du corps (HologramRig.spot), départ (s), arc]


func setup(world: MineFloor, rig: HologramRig, c: Color) -> void:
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


func tint(c: Color) -> void:
	material_override.set_shader_parameter("tint", c)


## Lance le transfert : leaving, du corps vers l'objectif de cam ; sinon l'inverse. Faux sans caméra.
func start(cam: SecurityCam, leaving: bool) -> bool:
	if cam == null:
		return false
	_cam = cam
	_out = leaving
	_t = 0.0
	_flights.clear()
	for i in COUNT:
		var bend := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).limit_length(1.0) * ARC
		_flights.append([_rig.spot(), randf() * SPREAD, bend])
	global_transform = Transform3D.IDENTITY
	visible = true
	return true


func running() -> bool:
	return _t >= 0.0


## Une image ; s'arrête quand tous sont arrivés.
func step(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if not is_instance_valid(_cam) or _t > SPREAD + FLIGHT:
		_t = -1.0
		visible = false
		return
	var lens := _cam.lens()
	for i in COUNT:
		var f: Array = _flights[i]
		var u := (_t - float(f[1])) / FLIGHT
		if u <= 0.0 or u >= 1.0:
			multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), lens))
			continue
		var spot: Array = f[0]
		var body: Vector3 = (spot[0] as Node3D).to_global(spot[1])
		var k := u * u if _out else 1.0 - (1.0 - u) * (1.0 - u)  # vers l'objectif : accélère ; vers le corps : freine
		var to_lens := k if _out else 1.0 - k
		var at := body.lerp(lens, to_lens) + (f[2] as Vector3) * sin(u * PI)
		var size := lerpf(1.0, 0.3, to_lens)
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), at))
		multimesh.set_instance_custom_data(i, Color(0, 0, 0, minf(u * 6.0, 1.0) * minf((1.0 - u) * 6.0, 1.0) * 0.9))
