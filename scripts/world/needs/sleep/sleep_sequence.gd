class_name SleepSequence
extends Node
## Un dodo : le joueur se glisse sous la couverture du lit (ou s'effondre sur place, vigilance à fond), les yeux se
## s'alourdissent par vagues (Eyelids), écran noir puis mini-jeu (SleepScreen), vigilance remise à zéro ; réveil couché,
## il se redresse et se lève là d'où il s'était couché (_rise).
## Au lit, il est vraiment couché : l'œil sur l'oreiller, sur le dos, la souris ne fait que tourner un peu la tête.
## Après une mort (DeathFall, wake_in) : réveil seul, déjà couché dans le lit de l'étage, puis il se redresse et se
## lève à côté, peu à peu (_rise).

const EYE := Vector3(-0.08, 1.3, 1.4)  # œil couché, la tête sur l'oreiller (repère du lit)
const LOW := 0.35  # caméra au-dessus du point du joueur, couché : ce point reste sur le matelas
const TILT := 1.2  # regard au repos : le plafond, un peu vers les pieds (rad depuis l'horizontale)
const TILTS := Vector2(0.8, 1.75)  # menton vers la poitrine, tête renversée vers la tête de lit
const TURN := 0.45  # tête tournée sur l'oreiller, de chaque côté (rad)
const BESIDE := Vector3(-1.6, 0.0, 0.3)  # pieds à côté du lit, côté salle (repère du lit : origine au sol)
const DEAD_WAKE := 2.2  # les yeux se rouvrent, après une mort (s)
const SIT := Vector3(-0.3, 1.85, 0.85)  # œil assis dans le lit, avant de se lever (repère du lit)
const RISE := Vector2(1.6, 1.4)  # au réveil : se redresser, puis se lever (s)

var w: MineFloor
var bed: Bed
var _from := Vector3.ZERO
var _cam := Vector3.ZERO  # rotation de la caméra avant le dodo
var _cam_y := 0.0
var _mask := 0
var _turn := 0.0
var _tilt := TILT
var _waking := false  # réveil seul (wake_in)


static func begin(world: MineFloor, at_bed: Bed) -> void:
	var s := SleepSequence.new()
	s.w = world
	s.bed = at_bed
	world.needs.sleeping = true
	world.needs.add_child(s)


## Réveil dans le lit de l'étage, après une mort : couché, les yeux fermés (DeathFall les a clos), ils se rouvrent.
static func wake_in(world: MineFloor) -> void:
	var s := SleepSequence.new()
	s.w = world
	s._waking = true
	var frame := world.level.get_node_or_null("Bed")
	if frame:
		for c in frame.get_children():
			if c is Bed:
				s.bed = c
	world.needs.sleeping = true
	world.needs.add_child(s)


func _ready() -> void:
	if _waking:
		_wake()
	else:
		_run()


func _wake() -> void:
	var p := w.player
	p.locked = true
	_cam = Vector3.ZERO
	_cam_y = p.cam.position.y
	if bed:
		_from = bed.to_global(BESIDE)
		_lie_down(p)
		p.global_position = bed.to_global(EYE - Vector3.UP * LOW)
		p.rotation.y = bed.global_rotation.y
		p.cam.position.y = LOW
		p.cam.global_basis = _lying()
		p.look = _look
		w.needs.lying = Pose.BED
	await get_tree().create_timer(0.8, false).timeout
	await w.needs.effects.lids.wake(DEAD_WAKE).finished
	await get_tree().create_timer(0.8, false).timeout
	await _rise(p)
	_stand(p)
	p.show_tools(true)
	p.locked = false
	w.needs.sleeping = false
	queue_free()


func _lie_down(p: Player) -> void:
	_mask = p.collision_mask
	p.drive = func(_dir, _lift, _delta): return Vector3.ZERO
	p.collision_mask = 0
	p.shadow.vanish(true)  # son ombre, debout, traverserait le lit


## Au réveil, peu à peu : assis dans le lit (regard vers ses pieds), puis debout (à côté du lit après une mort, là
## d'où il s'était couché sinon), la vue d'avant.
func _rise(p: Player) -> void:
	if not bed:
		return
	p.look = func(_d): pass
	var flat := Basis(Vector3.UP, p.rotation.y)
	var poses := [[p.cam.global_position, p.cam.global_basis.get_rotation_quaternion()],
		[bed.to_global(SIT), (flat * Basis(Vector3.RIGHT, -0.3)).get_rotation_quaternion()],
		[_from + Vector3.UP * _cam_y, (flat * Basis(Vector3.RIGHT, _cam.x)).get_rotation_quaternion()]]
	for k in 2:
		var a: Array = poses[k]
		var b: Array = poses[k + 1]
		var t := create_tween()
		t.tween_method(func(x: float):
			var eye: Vector3 = a[0].lerp(b[0], x)
			p.cam.position.y = lerpf(LOW, _cam_y, x) if k == 1 else LOW
			p.global_position = eye - Vector3.UP * p.cam.position.y
			p.cam.global_basis = Basis(a[1].slerp(b[1], x)), 0.0, 1.0, RISE[k]).set_trans(Tween.TRANS_SINE)
		await t.finished


## Debout, là où il était (ou à côté du lit), la vue d'avant.
func _stand(p: Player) -> void:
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


func _run() -> void:
	var p := w.player
	var lids: Eyelids = w.needs.effects.lids
	p.locked = true
	_from = p.global_position
	_cam = p.cam.rotation
	_cam_y = p.cam.position.y
	if bed:
		_lie_down(p)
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
	w.needs.relieve("sleep")  # le sommeil repose en entier, mini-jeu perdu ou non
	w.needs.done.emit("sleep")
	await lids.wake(1.4).finished
	await get_tree().create_timer(0.4, false).timeout
	await _rise(p)
	_stand(p)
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
