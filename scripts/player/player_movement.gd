class_name PlayerMovement
extends RefCounted
## Déplacements du joueur : marche, accroupi (C), glissade et saut glissé (élan orientable en l'air, à la
## Satisfactory). Possède la capsule de collision, dont la hauteur suit la posture.

const STAND_H := 1.8
const CROUCH_H := 1.1
const SQUASH_H := 0.7  # plaqué au sol (squash = 1) : plus bas qu'accroupi
const CROUCH_SPEED := 2.5
const SLIDE_BOOST := 1.6  # élan donné au début d'une glissade
const SLIDE_TIME := 0.6  # durée d'une glissade : l'élan retombe à zéro, vite au début puis plus doucement
const SLIDE_JUMP := 1.3  # un saut depuis une glissade amplifie l'élan
const AIR_ACCEL := 9.0  # contrôle en l'air : oriente l'élan sans en ajouter
const AIR_DRAG := 0.6  # perte d'élan en l'air au-delà de la vitesse de marche (m/s²)
const MAX_SPEED := Player.SPEED * 3.0  # les sauts glissés enchaînés ne s'emballent pas
const SHOVE := 16.0  # poussée (push) : freinage (m/s²), d'un élan qui s'éteint pile au bout du chemin
const SLAM := 4.0  # filé (hurl) : vitesse contre un mur à partir de laquelle il s'y écrase (m/s)
const BOUNCE := 0.35  # part de l'élan gardée en rebondissant
const SHOVE_TOP := 17.0  # vitesse au plus fort de la poussée (m/s)

var crouching := false
var sliding := false
var cap := CapsuleShape3D.new()
var col := CollisionShape3D.new()
var squash := 0.0  # imposé du dehors (montée express : ElevatorExpress), 0 à 1 : de debout à écrasé, sans pouvoir s'accroupir
var flung := false  # projeté (knock) : la montée garde sa gravité normale jusqu'à l'atterrissage
var hurled := false  # filé contre les murs (hurl) : élan intact, sans contrôle, jusqu'à l'atterrissage
var _dash := Vector3.ZERO  # son élan à plat avant de heurter quoi que ce soit (rebound)
var path: Array[Vector3] = []  # repoussé (push) : points à rejoindre dans l'ordre (globaux) ; la vue reste libre
var _tail: Array[float] = []  # longueur du chemin de chaque point jusqu'au bout
var _push_done := Callable()
var _push_last := INF  # reste du chemin à l'image d'avant
var _push_stuck := 0.0  # temps sans avancer (s) : la poussée s'arrête là
var _was_on_floor := true
var _slide_t := 0.0
var _slide_speed := 0.0  # vitesse au début de la glissade
var _roll := 1.0  # côté où penche la tête, tiré à chaque glissade
var _tilt := 0.0  # roulis de la glissade, lissé (la vue retournée, Player.flip, s'y ajoute)


func _init() -> void:
	cap.radius = 0.35
	cap.height = STAND_H
	col.shape = cap
	col.position.y = STAND_H / 2


## Marche, accroupi (C) et glissade : s'accroupir en courant fait glisser (on garde la glissade en atterrissant
## accroupi) ; sauter d'une glissade donne un grand élan, qu'on oriente en l'air sans le perdre.
func step(p: Player, delta: float, dir: Vector3, want_crouch: bool, jump: bool, on_floor: bool) -> void:
	var flat := Vector3(p.velocity.x, 0, p.velocity.z)
	if flung and on_floor and p.velocity.y <= 0.0:
		flung = false
	hurled = hurled and flung
	if hurled:
		dir = Vector3.ZERO
		want_crouch = false
		jump = false
		_dash = flat
	if want_crouch and on_floor and not sliding and not p.grounded and flat.length() > Player.SPEED * 0.8:
		if not crouching:
			flat *= SLIDE_BOOST
			_start_slide(flat)
		elif not _was_on_floor:
			_start_slide(flat)
	_was_on_floor = on_floor
	crouching = squash <= 0.0 and (want_crouch or (crouching and not _head_clear(p)))
	jump = jump and squash <= 0.0
	if not crouching or _slide_t >= SLIDE_TIME:
		sliding = false
	if jump:
		p.velocity.y = Player.JUMP
		if sliding:
			flat *= SLIDE_JUMP
		sliding = false
	if sliding and on_floor:
		_slide_t += delta
		var k := 1.0 - minf(_slide_t / SLIDE_TIME, 1.0)
		flat = (flat.normalized() + dir * 0.6 * delta).normalized() * _slide_speed * k * k
	elif on_floor and not jump and not flung:
		flat = flat.move_toward(dir * (CROUCH_SPEED if crouching else lerpf(Player.SPEED, CROUCH_SPEED, squash)) * p.pace * p.drag * p.world.bonuses.mult("haste") * p.cine.pace(),
				(CineMode.ACCEL if p.cine.on else Player.SPEED * 10) * delta)
	elif not hurled:
		var keep := minf(maxf(flat.length() - AIR_DRAG * delta, Player.SPEED), MAX_SPEED)
		flat = (flat + dir * AIR_ACCEL * delta).limit_length(keep)
	p.velocity.x = flat.x
	p.velocity.z = flat.z
	var tall := CROUCH_H if crouching else lerpf(STAND_H, SQUASH_H, squash)  # écrasé peu à peu, depuis debout
	cap.height = move_toward(cap.height, tall, delta * 6)
	col.position.y = cap.height / 2
	if not p.locked:  # en vue écran, la caméra appartient à ScreenUI
		p.cam.position.y = cap.height - 0.2
		_tilt = lerpf(_tilt, -0.06 * _roll if sliding else 0.0, delta * 8)
		p.cam.rotation.z = _tilt + p.flip


func _start_slide(flat: Vector3) -> void:
	sliding = true
	_slide_t = 0.0
	_slide_speed = minf(flat.length(), MAX_SPEED)
	_roll = [-1.0, 1.0].pick_random()


## Assez de place au-dessus pour se relever.
func _head_clear(p) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 0.5, p.global_position + Vector3.UP * (STAND_H + 0.05), 1)
	q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Projeté (dalle de l'inondation, infiltration) : vitesse imposée, en l'air sans frein ni saut écourté jusqu'au sol.
func knock(p: Player, v: Vector3) -> void:
	p.velocity = v
	flung = true
	hurled = false
	sliding = false


## Bloc ou boss sur la tête (BlockFall) : filé vers les murs comme une pépite écrasée, plus vite que tout élan du joueur,
## sans pouvoir se diriger avant de retomber au sol. Sans effet en vol (mode cinématique, épreuve).
func hurl(p: Player, v: Vector3) -> void:
	if p.cine.flying or p.drive.is_valid():
		return
	p.emotes.stop()  # couché au sol (étoile) : arraché
	knock(p, v)
	hurled = true
	_dash = _flat(v)


## Après move_and_slide : filé (hurl), il s'écrase contre le mur ou le meuble heurté et en rebondit.
func rebound(p: Player) -> void:
	if not hurled:
		return
	for i in p.get_slide_collision_count():
		var hit := p.get_slide_collision(i)
		var n := _flat(hit.get_normal())
		if n.length() < 0.7 or _dash.dot(n.normalized()) > -SLAM:
			continue
		_dash = _dash.bounce(n.normalized()) * BOUNCE
		p.velocity.x = _dash.x
		p.velocity.z = _dash.z
		p.shake(1.4, 0.5)
		p.world.sfx.at("land", hit.get_position(), 0.0, 0.08)
		p.world.dust(hit.get_position(), MineFloor.GREY)
		return


## Repoussé (FreezeTrial) le long de points (globaux), sans téléportation : une poussée, forte au départ, qui
## freine jusqu'à s'arrêter au dernier point ; ni marche ni saut tant que ça dure ; done appelé à l'arrivée (ou là où
## un obstacle l'arrête).
func push(points: Array, done := Callable()) -> void:
	path.assign(points)
	_tail.resize(path.size())
	var run := 0.0
	for k in range(path.size() - 1, -1, -1):
		_tail[k] = run
		if k > 0:
			run += _flat(path[k] - path[k - 1]).length()
	_push_done = done
	_push_last = INF
	_push_stuck = 0.0


func pushing() -> bool:
	return not path.is_empty()


## Après step : la vitesse au sol suit le chemin, de toute la longueur que permet l'élan de cette image.
func steer(p: Player, delta: float) -> void:
	if path.is_empty():
		return
	var at := p.global_position
	var left := _flat(path[0] - at).length() + _tail[0]
	_push_stuck = _push_stuck + delta if left > _push_last - 0.01 else 0.0
	_push_last = left
	var budget := clampf(sqrt(2.0 * SHOVE * left), 1.5, SHOVE_TOP) * delta
	var goal := at
	while not path.is_empty():
		var seg := _flat(path[0] - goal)
		var l := seg.length()
		if l > budget:
			goal += seg / l * budget
			break
		budget -= l
		goal = Vector3(path[0].x, at.y, path[0].z)
		path.pop_front()
		_tail.pop_front()
	var v := _flat(goal - at) / delta
	p.velocity.x = v.x
	p.velocity.z = v.z
	if path.is_empty() or _push_stuck > 0.5:
		path.clear()
		_tail.clear()
		var done := _push_done
		_push_done = Callable()
		if done.is_valid():
			done.call()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
