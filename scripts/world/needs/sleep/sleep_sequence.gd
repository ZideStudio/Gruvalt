class_name SleepSequence
extends Node
## Un dodo : le joueur se glisse sous la couverture du lit (ou s'effondre sur place, vigilance à fond), les yeux se
## s'alourdissent par vagues (Eyelids), écran noir puis mini-jeu (SleepScreen), réveil au même endroit, vigilance remise à zéro.
## Au lit, il est vraiment couché : l'œil sur l'oreiller, sur le dos, la souris ne fait que tourner un peu la tête.

const EYE := Vector3(-0.08, 1.3, 1.4)  # œil couché, la tête sur l'oreiller (repère du lit)
const LOW := 0.35  # caméra au-dessus du point du joueur, couché : ce point reste sur le matelas
const TILT := 1.2  # regard au repos : le plafond, un peu vers les pieds (rad depuis l'horizontale)
const TILTS := Vector2(0.8, 1.75)  # menton vers la poitrine, tête renversée vers la tête de lit
const TURN := 0.45  # tête tournée sur l'oreiller, de chaque côté (rad)

var w: MineFloor
var bed: Bed
var _from := Vector3.ZERO
var _cam := Vector3.ZERO  # rotation de la caméra avant le dodo
var _cam_y := 0.0
var _mask := 0
var _turn := 0.0
var _tilt := TILT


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
	_cam = p.cam.rotation
	_cam_y = p.cam.position.y
	if bed:
		_mask = p.collision_mask
		p.drive = func(_dir, _lift, _delta): return Vector3.ZERO
		p.collision_mask = 0
		p.shadow.vanish(true)  # son ombre, debout, traverserait le lit
		var to := bed.to_global(EYE - Vector3.UP * LOW)
		var yaw := p.rotation.y
		var q := p.cam.global_basis.get_rotation_quaternion()
		var t := create_tween()
		t.tween_method(func(k: float):
			p.global_position = _from.lerp(to, k)
			p.rotation.y = lerp_angle(yaw, bed.global_rotation.y, k)
			p.cam.position.y = lerpf(_cam_y, LOW, k)
			p.cam.global_basis = Basis(q.slerp(_lying().get_rotation_quaternion(), k)), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE)
		await t.finished
		p.look = _look
		w.needs.lying = Pose.BED
	else:
		w.needs.lying = Pose.FLOOR
	await lids.fall_asleep().finished
	var screen := SleepScreen.new(p)
	w.add_child(screen)
	await screen.finished
	w.needs.lying = Pose.STAND
	if bed:
		p.look = Callable()
		p.global_position = _from
		p.cam.position.y = _cam_y
		p.shadow.vanish(p.cine.on)
		p.collision_mask = _mask
		p.drive = Callable()
		p.velocity = Vector3.ZERO
	p.cam.rotation = _cam
	w.needs.relieve("sleep")  # le sommeil repose en entier, mini-jeu perdu ou non
	w.needs.done.emit("sleep")
	await lids.wake(1.4).finished
	p.locked = false
	w.needs.sleeping = false
	queue_free()


## Regard couché : sur le dos, la tête vers l'oreiller ; _turn la tourne autour de l'axe du corps, _tilt la relève.
func _lying() -> Basis:
	return bed.global_basis.orthonormalized() * Basis(Vector3.BACK, _turn) * Basis(Vector3.RIGHT, _tilt)


## Souris, couché (Player.look) : la tête bouge à peine.
func _look(d: Vector2) -> void:
	_turn = clampf(_turn - d.x, -TURN, TURN)
	_tilt = clampf(_tilt - d.y, TILTS.x, TILTS.y)
	w.player.cam.global_basis = _lying()
