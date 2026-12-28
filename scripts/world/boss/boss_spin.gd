class_name BossSpin
extends Node
## Le bloc du boss (BossTrial) qui tourbillonne : vent qui monte, poussière en spirale, lumières rouges qui vacillent.
## Il tourne de lui-même de plus en plus vite (turning), ou laisse la rotation à qui le lance. Arrêt net : stop().

const SPEED := 9.0  # vitesse de rotation au plus fort (rad/s)

var trial: BossTrial
var k := 0.0  # intensité, de 0 à 1
var turning := true
var _ramp := 1.0  # montée (s)
var _on := true
var _wind: AudioStreamPlayer3D
var _flicker := 0.0
var _dust := 0.0


static func run(boss: BossTrial, ramp: float, turn := true) -> BossSpin:
	var s := BossSpin.new()
	s.trial = boss
	s._ramp = ramp
	s.turning = turn
	boss.add_child(s)
	return s


## Centre du bloc (global).
func center() -> Vector3:
	var b := trial.block
	return b.global_position + Vector3.UP * b.size / 2.0 if is_instance_valid(b) else trial.w.level.global_position


func _ready() -> void:
	_wind = trial.w.sfx.loop("synth_dead_wind", center(), -6.0)
	if is_instance_valid(_wind):
		_wind.pitch_scale = 0.6


func _process(delta: float) -> void:
	if not _on or not is_instance_valid(trial.block):
		return
	var w := trial.w
	k = minf(k + delta / _ramp, 1.0)
	if turning:
		trial.block.rotation.y += SPEED * k * delta
	if is_instance_valid(_wind):
		_wind.pitch_scale = lerpf(0.6, 1.5, k)
		_wind.volume_db = lerpf(-6.0, 4.0, k)
	_flicker -= delta
	if _flicker <= 0.0:
		_flicker = randf_range(0.05, 0.18)
		trial.lights.paint(BossTrial.RED if randf() < 0.6 else Color(0.25, 0.0, 0.0))
	_dust -= delta
	if _dust <= 0.0:
		_dust = lerpf(0.3, 0.05, k)
		var a := randf() * TAU
		var r := trial.block.size * randf_range(0.7, 1.6)
		w.dust(center() + Vector3(cos(a) * r, randf_range(-1.0, 1.5), sin(a) * r), BossNubs.BLACK)


func stop() -> void:
	_on = false
	trial.w.sfx.stop_loop(_wind)


func _exit_tree() -> void:
	trial.w.sfx.stop_loop(_wind)
