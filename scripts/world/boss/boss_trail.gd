class_name BossTrail
extends Node3D
## Traînée de pixels rouges du boss en phase 2 (BossNubs, single) : de la pépite rouge cassée à la suivante, en arc
## hors de la face, pour montrer où tourner la caméra. Une tête lumineuse sème des pixels qui rapetissent sur place ;
## elle arrive à peu près quand la suivante a fini de rougir (BossNubs.WARM). Dans le repère de BossNubs.

const SPEED := 5.0  # vitesse de la tête (m/s)
const MIN_TIME := 0.35  # durée du trajet, bornée (s)
const MAX_TIME := 0.9
const BULGE := 0.25  # écart de l'arc à la face, en part de la distance (+ LIFT)
const LIFT := 0.15  # (m)
const HEAD := 0.11  # côté de la tête (m)
const PIXEL := 0.06  # côté des pixels semés (m)
const EVERY := 0.018  # intervalle entre deux pixels semés (s)
const JITTER := 0.05  # écart des pixels au chemin (m)
const FADE := 0.7  # durée de vie d'un pixel (s)

var w: MineFloor
var _a: Vector3
var _b: Vector3
var _ctrl: Vector3
var _time := 0.5
var _t := 0.0
var _sow := 0.0
var _head: MeshInstance3D
var _pixels: Array = []  # [mesh, âge]


## Traînée de a vers b (repère de parent), sur la face de normale n ; se libère d'elle-même.
static func run(parent: Node3D, world: MineFloor, a: Vector3, b: Vector3, n: Vector3) -> void:
	var t := BossTrail.new()
	t.w = world
	t._a = a
	t._b = b
	var d := a.distance_to(b)
	t._ctrl = (a + b) / 2.0 + n * (d * BULGE + LIFT)
	t._time = clampf(d / SPEED, MIN_TIME, MAX_TIME)
	parent.add_child(t)


func _ready() -> void:
	_head = _cube(HEAD, BossNubs.GLOW)
	_head.position = _a


func _cube(size: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = w.cube(size)
	mi.material_override = w.material(c, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation = Vector3(randf(), randf(), randf()) * TAU
	add_child(mi)
	return mi


## Point de l'arc (courbe de Bézier quadratique) à k de 0 à 1.
func _at(k: float) -> Vector3:
	return _a.lerp(_ctrl, k).lerp(_ctrl.lerp(_b, k), k)


func _process(delta: float) -> void:
	_t += delta
	if _head != null:
		var k := ease(minf(_t / _time, 1.0), -1.6)  # lent au départ et à l'arrivée
		_head.position = _at(k)
		_head.rotate_y(delta * 9.0)
		_sow += delta
		while _sow >= EVERY:
			_sow -= EVERY
			var c: Color = BossNubs.RED if randf() < 0.6 else BossNubs.GLOW
			var p := _cube(PIXEL * randf_range(0.6, 1.2), c)
			p.position = _head.position + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * JITTER
			_pixels.append([p, 0.0])
		if _t >= _time:
			_head.queue_free()
			_head = null
	for e in _pixels:
		e[1] += delta
		e[0].scale = Vector3.ONE * maxf(1.0 - e[1] / FADE, 0.01)
	while not _pixels.is_empty() and _pixels[0][1] >= FADE:
		_pixels.pop_front()[0].queue_free()
	if _head == null and _pixels.is_empty():
		queue_free()
