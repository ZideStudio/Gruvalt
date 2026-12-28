class_name BossTrail
extends Node3D
## Traînée de pixels rouges du boss : de la pépite rouge cassée à la suivante (BossNubs, single), en arc hors de la
## face, d'une face à la suivante en tournant autour du bloc (BossNubs, quad), ou d'un bloc de la salle à l'autre
## (BossScatter), plus grosse, pour montrer où tourner la caméra. Une tête
## lumineuse sème des pixels qui rapetissent sur place ; sur une face, elle arrive à peu près quand la suivante a fini de
## rougir (BossNubs.WARM). Dans le repère de qui la lance.

signal arrived  ## la tête est au bout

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
const FAR_SPEED := 14.0  # d'un bloc de la salle à l'autre (m/s)
const FAR_TIME := Vector2(0.5, 1.4)  # durée de ce trajet, bornée (s)
const FAR_SCALE := 2.4  # tête et pixels d'autant plus gros
const AROUND_OFF := 0.25  # d'une face à l'autre : écart aux faces (m)
const AROUND_TIME := Vector2(0.6, 1.2)  # durée de ce trajet, bornée (s)
const AROUND_SPEED := 8.0  # (m/s)
const AROUND_SCALE := 1.6

var w: MineFloor
var _a: Vector3
var _b: Vector3
var _ctrl: Vector3
var _path := PackedVector3Array()  # trajet en ligne brisée, au lieu de l'arc
var _time := 0.5
var _t := 0.0
var _sow := 0.0
var _big := 1.0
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


## Traînée de a (face de normale na) vers b (face voisine, nb) d'un bloc de demi-côté half, en longeant les deux faces et
## en tournant à leur arête.
static func around(parent: Node3D, world: MineFloor, a: Vector3, na: Vector3, b: Vector3, nb: Vector3, half: float) -> void:
	var lift := half + AROUND_OFF
	var from := a + na * (lift - a.dot(na))
	var to := b + nb * (lift - b.dot(nb))
	var edge := (na + nb) * lift
	var d1 := from.distance_to(Vector3(edge.x, from.y, edge.z))
	var d2 := to.distance_to(Vector3(edge.x, to.y, edge.z))
	edge.y = lerpf(a.y, b.y, d1 / maxf(d1 + d2, 0.001))
	var t := BossTrail.new()
	t.w = world
	t._a = a
	t._b = b
	t._path = PackedVector3Array([a, from, edge, to, b])
	t._big = AROUND_SCALE
	var length := a.distance_to(from) + from.distance_to(edge) + edge.distance_to(to) + to.distance_to(b)
	t._time = clampf(length / AROUND_SPEED, AROUND_TIME.x, AROUND_TIME.y)
	parent.add_child(t)


## Longue traînée de a vers b, en courbe par le point de contrôle ctrl.
static func far(parent: Node3D, world: MineFloor, a: Vector3, b: Vector3, ctrl: Vector3) -> BossTrail:
	var t := BossTrail.new()
	t.w = world
	t._a = a
	t._b = b
	t._ctrl = ctrl
	t._big = FAR_SCALE
	t._time = clampf(a.distance_to(b) / FAR_SPEED, FAR_TIME.x, FAR_TIME.y)
	parent.add_child(t)
	return t


func _ready() -> void:
	_head = _cube(HEAD * _big, BossNubs.GLOW)
	_head.position = _a


func _cube(size: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = w.cube(size)
	mi.material_override = w.material(c, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation = Vector3(randf(), randf(), randf()) * TAU
	add_child(mi)
	return mi


## Point du trajet à k de 0 à 1 : l'arc (courbe de Bézier quadratique), ou la ligne brisée.
func _at(k: float) -> Vector3:
	if not _path.is_empty():
		var length := 0.0
		for i in range(1, _path.size()):
			length += _path[i - 1].distance_to(_path[i])
		var rest := k * length
		for i in range(1, _path.size() - 1):
			var d := _path[i - 1].distance_to(_path[i])
			if rest <= d:
				return _path[i - 1].lerp(_path[i], rest / maxf(d, 0.001))
			rest -= d
		var last := _path.size() - 1
		return _path[last - 1].lerp(_path[last], minf(rest / maxf(_path[last - 1].distance_to(_path[last]), 0.001), 1.0))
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
			var p := _cube(PIXEL * _big * randf_range(0.6, 1.2), c)
			p.position = _head.position + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * JITTER * _big
			_pixels.append([p, 0.0])
		if _t >= _time:
			_head.queue_free()
			_head = null
			arrived.emit()
	for e in _pixels:
		e[1] += delta
		e[0].scale = Vector3.ONE * maxf(1.0 - e[1] / FADE, 0.01)
	while not _pixels.is_empty() and _pixels[0][1] >= FADE:
		_pixels.pop_front()[0].queue_free()
	if _head == null and _pixels.is_empty():
		queue_free()
