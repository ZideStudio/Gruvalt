class_name SleepSequence
extends Node
## Un dodo : le joueur se glisse sous la couverture du lit (ou s'effondre sur place, vigilance à fond), les yeux se
## s'alourdissent par vagues (Eyelids), écran noir puis mini-jeu (SleepScreen), réveil au même endroit, vigilance remise à zéro.

var w: MineFloor
var bed: Bed
var _from := Vector3.ZERO
var _pitch := 0.0
var _mask := 0


static func begin(world: MineFloor, at_bed: Bed) -> void:
	var s := SleepSequence.new()
	s.w = world
	s.bed = at_bed
	world.needs.sleeping = true
	world.needs.add_child(s)


func _ready() -> void:
	_run()


func _run() -> void:
	var p := w.player
	var lids: Eyelids = w.needs.effects.lids
	p.locked = true
	_from = p.global_position
	_pitch = p.cam.rotation.x
	if bed:
		_mask = p.collision_mask
		p.drive = func(_dir, _lift, _delta): return Vector3.ZERO
		p.collision_mask = 0
		var yaw := bed.global_rotation.y
		var t := create_tween().set_parallel()
		t.tween_property(p, "global_position", bed.to_global(Vector3(0.0, 1.55, 1.1)), 1.1).set_trans(Tween.TRANS_SINE)
		t.tween_property(p, "rotation:y", yaw, 1.1)
		t.tween_property(p.cam, "rotation:x", 1.1, 1.1)
		await t.finished
		w.needs.lying = Pose.BED
	else:
		w.needs.lying = Pose.FLOOR
	await lids.fall_asleep().finished
	var screen := SleepScreen.new(p)
	w.add_child(screen)
	await screen.finished
	w.needs.lying = Pose.STAND
	if bed:
		p.global_position = _from
		p.collision_mask = _mask
		p.drive = Callable()
		p.velocity = Vector3.ZERO
	p.cam.rotation.x = _pitch
	w.needs.relieve("sleep")  # le sommeil repose en entier, mini-jeu perdu ou non
	w.needs.done.emit("sleep")
	await lids.wake(1.4).finished
	p.locked = false
	w.needs.sleeping = false
	queue_free()
