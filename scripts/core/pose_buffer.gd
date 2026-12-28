class_name PoseBuffer
extends RefCounted
## Poses reçues d'un joueur (Wire.POSE), rangées par leur heure (NetClock) : sample() rend la pose à montrer
## maintenant, interpolée entre les deux qui l'encadrent, un peu en retard (NetClock.DELAY) ; au-delà de la dernière,
## la position file encore EXTRA s à sa vitesse puis s'arrête. Le reste (outil, drapeaux) vient de la pose d'avant ;
## un changement de repère (salle, cabine) ne s'interpole pas.

const SIZE := 8
const EXTRA := 0.1  ## s d'extrapolation au plus

var clock: NetClock
var _poses: Array[Pose] = []
var _times := PackedFloat64Array()


func _init(c: NetClock = null) -> void:
	clock = c if c else NetClock.new()


## Nouvelle pose (copiée) ; faux si elle n'est pas plus récente que la dernière.
func push(p: Pose) -> bool:
	var u := clock.stamp(p.seq)
	if not _times.is_empty() and u <= _times[-1]:
		if u < _times[0] - 1.0:  # bien plus ancienne que tout : l'horloge est repartie, on aussi
			clear()
		else:
			return false
	var q: Pose = _poses.pop_front() if _poses.size() >= SIZE else Pose.new()
	if _times.size() >= SIZE:
		_times.remove_at(0)
	q.copy_from(p)
	_poses.append(q)
	_times.append(u)
	return true


func empty() -> bool:
	return _poses.is_empty()


func clear() -> void:
	_poses.clear()
	_times.clear()


## La plus récente reçue (null : aucune).
func latest() -> Pose:
	return _poses[-1] if not _poses.is_empty() else null


## Pose à montrer maintenant, écrite dans into ; faux s'il n'y en a aucune.
func sample(into: Pose) -> bool:
	if _poses.is_empty():
		return false
	var t := clock.play()
	var n := _poses.size()
	if n == 1 or t <= _times[0]:
		into.copy_from(_poses[0] if t <= _times[0] else _poses[-1])
		return true
	if t >= _times[-1]:  # en avance sur le flux : on file un peu, puis on attend
		var a := _poses[-2]
		var b := _poses[-1]
		into.copy_from(b)
		var dt := _times[-1] - _times[-2]
		if a.in_cabin == b.in_cabin and a.settled == b.settled and dt > 0.001:
			into.pos = b.pos + (b.pos - a.pos) / dt * minf(t - _times[-1], EXTRA)
		return true
	var i := n - 2
	while i > 0 and _times[i] > t:
		i -= 1
	var a := _poses[i]
	var b := _poses[i + 1]
	var k := clampf((t - _times[i]) / maxf(_times[i + 1] - _times[i], 0.001), 0.0, 1.0)
	into.copy_from(a)
	if a.in_cabin != b.in_cabin or a.settled != b.settled:  # autre repère : un saut, pas un pas
		return true
	into.pos = a.pos.lerp(b.pos, k)
	into.yaw = lerp_angle(a.yaw, b.yaw, k)
	into.pitch = lerpf(a.pitch, b.pitch, k)
	into.crouch = lerpf(a.crouch, b.crouch, k)
	if a.tool == b.tool:
		into.gesture = lerpf(a.gesture, b.gesture, k)
	return true
