class_name CabinFlicker
extends RefCounted
## Vacillement du plafonnier sur le fusible grillé (CabinPower.energy) : de longs calmes, puis des salves de creux
## brefs, parfois une lente baisse de tension. Durées, profondeurs et nombre tirés au hasard à chaque fois : jamais un
## rythme qu'on reconnaisse.

const CALM := Vector2(0.8, 9.0)  # entre deux salves (s), le plus souvent court
const DIPS := Vector2i(1, 6)  # creux d'une salve
const DIP := Vector2(0.03, 0.13)  # durée d'un creux (s)
const REST := Vector2(0.03, 0.4)  # entre deux creux d'une salve (s)
const DEPTH := Vector2(0.12, 0.55)  # part de lumière perdue dans un creux
const SAG := 0.22  # chance qu'une baisse lente remplace une salve
const SAG_TIME := Vector2(0.5, 1.8)
const SAG_DEPTH := Vector2(0.1, 0.3)
const SNAP := 18.0  # vitesse d'un creux (part de lumière par seconde)

var _level := 1.0
var _goal := 1.0
var _speed := SNAP
var _left := randf_range(CALM.x, CALM.y)  # avant le prochain changement (s)
var _dips := 0  # creux encore à venir dans la salve


## Part de la lumière qui reste, delta s plus tard.
func step(delta: float) -> float:
	_left -= delta
	if _left <= 0.0:
		_next()
	_level = move_toward(_level, _goal, _speed * delta)
	return _level


func _next() -> void:
	if _goal < 1.0:  # fin d'un creux : le suivant de la salve, ou le calme
		_goal = 1.0
		_left = _pick(REST) if _dips > 0 else _pick(CALM)
		return
	if _dips <= 0 and randf() < SAG:
		_left = randf_range(SAG_TIME.x, SAG_TIME.y)
		_goal = 1.0 - randf_range(SAG_DEPTH.x, SAG_DEPTH.y)
		_speed = 2.0 * (1.0 - _goal) / _left
		return
	if _dips <= 0:
		_dips = randi_range(DIPS.x, DIPS.y)
	_dips -= 1
	_speed = SNAP
	_goal = 1.0 - _pick(DEPTH)
	_left = randf_range(DIP.x, DIP.y)


## Tirage penché vers le bas de l'intervalle : beaucoup de courts, quelques longs.
static func _pick(span: Vector2) -> float:
	return lerpf(span.x, span.y, pow(randf(), 2.0))
