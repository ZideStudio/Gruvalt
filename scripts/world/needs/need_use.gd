class_name NeedUse
extends Node
## Une action de besoin en cours (boire, s'asseoir aux toilettes, se coucher) : le joueur ne marche ni n'agit plus, la
## vue tourne mais ne descend pas sous `pitch_min`, il s'abaisse (`squash`) ; au bout de `time` s il est rendu et
## `done` est appelé. Une seule à la fois (NeedsRunner.start).

const EASE := 0.4  # descente et remontée (s)

var w: MineFloor
var time := 1.0
var squash := 0.0
var pitch_min := -1.5
var done := Callable()
var _t := 0.0


func _ready() -> void:
	w.player.locked = true
	w.player.pitch_min = pitch_min


## Vue bridée en tournant : ± half autour de center (rad) jusqu'à la fin de l'action.
func limit_yaw(center: float, half: float) -> void:
	w.player.yaw_center = center
	w.player.yaw_half = half


func _process(delta: float) -> void:
	_t += delta
	var p := w.player
	p.motion.squash = squash * clampf(minf(_t, time - _t) / EASE, 0.0, 1.0)
	p.cam.rotation.x = maxf(p.cam.rotation.x, pitch_min)
	if _t >= time:
		queue_free()
		if done.is_valid():
			done.call()


func _exit_tree() -> void:
	var p := w.player
	p.locked = false
	p.pitch_min = Player.PITCH_MIN
	p.yaw_half = -1.0
	p.motion.squash = 0.0
