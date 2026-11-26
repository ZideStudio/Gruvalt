class_name BossFace
extends RefCounted
## Visage dessiné en pépites noires sur la face à attaquer du bloc du boss (BossNubs) : yeux, pupilles, sourcils,
## bouche. En colère la première moitié du combat, surpris la seconde, triste sur la dernière face. Redessiné à chaque
## face, avec de légères variantes (regard, hauteur des sourcils, bouche de travers) et une intensité qui monte.
## Relief : certains traits (sourcils, pupilles, lèvres) ont une seconde couche posée sur la première, jamais seule.
## Coordonnées du dessin : x de -1 à 1 sur la largeur, y de -1 (bas) à 1 (haut), l'unité valant un demi-côté.

enum { ANGRY, SURPRISED, SAD }

const STEP := 0.8  # écart entre deux pépites d'un trait, en côtés de pépite : elles se touchent
const JITTER := 0.03  # décalage d'une pépite (m) : un trait vivant, pas une règle

var half := 0.0  # demi-côté du bloc (m)
var out: Array[Vector3] = []  # x le long de la face (m), y au-dessus du sol (m), z la couche (0, ou 1 : relief)


func _init(h: float) -> void:
	half = h


## Humeur à l'étape k sur total : en colère la première moitié, surpris ensuite, triste à la dernière face.
static func mood(k: int, total: int) -> int:
	if k >= total - 1:
		return SAD
	return ANGRY if k < total / 2.0 else SURPRISED


## Pépites du visage ; grow (0 à 1) : avancée du combat, l'expression s'accentue.
func draw(kind: int, grow: float) -> Array[Vector3]:
	out.clear()
	var ey := 0.3 + _j(0.03)
	var look := Vector2(_j(0.06), _j(0.04))  # le regard bouge d'une face à l'autre
	for s in [-1.0, 1.0]:
		var e := Vector2(0.4 * s + _j(0.02), ey + _j(0.02))
		match kind:
			ANGRY:
				_arc(e, 0.19, 0.12, 0.0, TAU)
				_blob(e + look * 0.5, 0.09)
				_line(e + Vector2(0.26 * s, 0.33 + _j(0.03)), e + Vector2(-0.16 * s, 0.18 - 0.05 * grow), 2, true)
			SURPRISED:
				var r := 0.19 + 0.03 * grow + _j(0.01)
				_arc(e, r, r, 0.0, TAU)
				_blob(e + look, 0.06)
				var b := r + 0.15 + _j(0.03)
				_arc(e + Vector2(0, 0.02), b, b, deg_to_rad(40.0), deg_to_rad(140.0), 1, true)
			SAD:
				_arc(e, 0.16, 0.1, PI, TAU)  # bas de l'œil
				_line(e + Vector2(-0.17 * s, 0.05), e + Vector2(0.17 * s, -0.02 - 0.03 * grow))  # paupière tombante
				_blob(e + Vector2(look.x * 0.5, -0.04), 0.08)
				_line(e + Vector2(0.18 * s, 0.13), e + Vector2(-0.13 * s, 0.3 + _j(0.03)), 1, true)
				if s > 0.0 or randf() < 0.5:  # larmes collées à la joue
					var t := e + Vector2(0.07 * s, -0.17)
					_line(t, t + Vector2(_j(0.02), -0.2 - 0.1 * randf()))
	var m := Vector2(_j(0.04), -0.5 + _j(0.03))
	var tilt := _j(0.04)  # bouche un peu de travers
	match kind:
		ANGRY:  # dents serrées
			var w := 0.36 + 0.04 * grow
			var top := 0.13
			var low := -0.13
			_line(m + Vector2(-w, top + tilt), m + Vector2(w, top - tilt), 1, true)
			_line(m + Vector2(-w, low + tilt), m + Vector2(w, low - tilt), 1, true)
			_line(m + Vector2(-w - 0.05, top + 0.04 + tilt), m + Vector2(-w - 0.05, low - 0.04 + tilt))
			_line(m + Vector2(w + 0.05, top + 0.04 - tilt), m + Vector2(w + 0.05, low - 0.04 - tilt))
			for x in [-w / 3.0, w / 3.0]:
				_line(m + Vector2(x, top - 0.04), m + Vector2(x, low + 0.04))
		SURPRISED:  # bouche en O
			_arc(m + Vector2(0, 0.02), 0.13, 0.18 + 0.04 * grow, 0.0, TAU, 1, true)
		SAD:  # coins tombants
			_arc(m + Vector2(0, -0.12), 0.3, 0.16, PI * 0.12 + tilt, PI * 0.88 + tilt, 2, true)
	return out


func _j(a: float) -> float:
	return randf_range(-a, a)


## Point du dessin en mètres sur la face.
func _m(p: Vector2) -> Vector2:
	return Vector2(p.x * half, half + p.y * half)


func _line(a: Vector2, b: Vector2, rows := 1, raised := false) -> void:
	_stroke(func(t: float) -> Vector2: return a.lerp(b, t), rows, raised)


## Arc d'ellipse de centre c, de l'angle a0 à a1 (trigonométrique, y vers le haut).
func _arc(c: Vector2, rx: float, ry: float, a0: float, a1: float, rows := 1, raised := false) -> void:
	_stroke(func(t: float) -> Vector2:
		var a := lerpf(a0, a1, t)
		return c + Vector2(cos(a) * rx, sin(a) * ry), rows, raised)


## Trait le long de path(t), t de 0 à 1 : une pépite tous les STEP côtés, rows rangées côte à côte ; raised : une
## seconde couche posée sur chacune.
func _stroke(path: Callable, rows: int, raised: bool) -> void:
	var step := BossNubs.SIZE * STEP
	var fine: Array[Vector2] = []
	for i in 65:
		fine.append(_m(path.call(i / 64.0)))
	var last := fine[0]
	_emit(fine[0], (fine[1] - fine[0]).normalized(), rows, raised, step)
	var run := 0.0
	for i in range(1, fine.size()):
		run += fine[i].distance_to(fine[i - 1])
		if run >= step:
			run = 0.0
			last = fine[i]
			_emit(fine[i], (fine[i] - fine[i - 1]).normalized(), rows, raised, step)
	if fine.back().distance_to(last) > step * 0.6:
		_emit(fine.back(), (fine[-1] - fine[-2]).normalized(), rows, raised, step)


func _emit(p: Vector2, along: Vector2, rows: int, raised: bool, step: float) -> void:
	var n := Vector2(-along.y, along.x)
	for r in rows:
		var q := p + n * (r - (rows - 1) / 2.0) * step + Vector2(_j(JITTER), _j(JITTER))
		out.append(Vector3(q.x, q.y, 0))
		if raised:
			out.append(Vector3(q.x + _j(0.02), q.y + _j(0.02), 1))


## Amas plein de rayon r autour de c, en relief : une pupille.
func _blob(c: Vector2, r: float) -> void:
	var p := _m(c)
	var step := BossNubs.SIZE * STEP
	var reach := r * half
	var k := ceili(reach / step)
	for i in range(-k, k + 1):
		for j in range(-k, k + 1):
			var q := p + Vector2(i + (j % 2) * 0.5, j * 0.87) * step
			if q.distance_to(p) <= reach + step * 0.1:
				out.append(Vector3(q.x, q.y, 0))
				out.append(Vector3(q.x + _j(0.03), q.y + _j(0.03), 1))
