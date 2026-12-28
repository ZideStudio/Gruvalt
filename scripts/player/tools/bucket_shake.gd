class_name BucketShake
extends RefCounted
## Secousse du versement du seau (Bucket) : allers-retours de la vue, relevés sur deux axes. De gauche à droite (lacet
## du joueur), un aller d'au moins bucket_shake[0] rad compte bucket_shake[1] s (good) ; tant qu'il compte,
## l'efficacité (power) monte de 0 à 1 en bucket_shake[2] s, sinon elle retombe en bucket_shake[3] s. Les mêmes allers
## de haut en bas (tangage de la caméra) ne comptent pas : mauvais geste (wrong), que la jauge (ShakeGauge) montre.

var power := 0.0
var _last := Vector2.ZERO  # lacet du joueur, tangage de la caméra à l'image d'avant
var _swing := Vector2.ZERO  # rotation de chaque axe depuis son dernier changement de sens (rad)
var _at := [-INF, -INF]  # dernier aller assez ample de chaque axe (s)


## Début d'un versement : efficacité à zéro, la vue d'ici sert de référence.
func reset(p: Player) -> void:
	power = 0.0
	_last = _view(p)
	_swing = Vector2.ZERO


func good() -> bool:
	return _now() - float(_at[0]) < float(Economy.data.bucket_shake[1])


## Secoué de haut en bas, sans l'être de gauche à droite.
func wrong() -> bool:
	return not good() and _now() - float(_at[1]) < float(Economy.data.bucket_shake[1])


## À chaque image du versement ; rend le sens d'un aller de gauche à droite qui vient de compter (1 vers la gauche,
## −1 vers la droite), 0 sinon.
func update(p: Player, delta: float) -> int:
	var cfg: Array = Economy.data.bucket_shake
	var v := _view(p)
	var d := Vector2(wrapf(v.x - _last.x, -PI, PI), v.y - _last.y)
	_last = v
	var side := 0
	for i in 2:
		if absf(d[i]) < 0.0001:
			continue
		if _swing[i] != 0.0 and signf(d[i]) != signf(_swing[i]):  # changement de sens : l'aller compte s'il était assez ample
			if absf(_swing[i]) >= float(cfg[0]):
				_at[i] = _now()
				if i == 0:
					side = int(signf(_swing[i]))
			_swing[i] = 0.0
		_swing[i] += d[i]
	power = clampf(power + (delta / float(cfg[2]) if good() else -delta / float(cfg[3])), 0.0, 1.0)
	return side


func _view(p: Player) -> Vector2:
	return Vector2(p.rotation.y, p.cam.rotation.x)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
