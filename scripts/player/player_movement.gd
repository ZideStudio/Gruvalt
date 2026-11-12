class_name PlayerMovement
extends RefCounted
## Déplacements du joueur : marche, accroupi (C), glissade et saut glissé (élan orientable en l'air, à la
## Satisfactory). Possède la capsule de collision, dont la hauteur suit la posture.

const STAND_H := 1.8
const CROUCH_H := 1.1
const CROUCH_SPEED := 2.5
const SLIDE_BOOST := 1.6  # élan donné au début d'une glissade
const SLIDE_TIME := 0.6  # durée d'une glissade : l'élan retombe à zéro, vite au début puis plus doucement
const SLIDE_JUMP := 1.3  # un saut depuis une glissade amplifie l'élan
const AIR_ACCEL := 9.0  # contrôle en l'air : oriente l'élan sans en ajouter
const AIR_DRAG := 0.6  # perte d'élan en l'air au-delà de la vitesse de marche (m/s²)
const MAX_SPEED := Player.SPEED * 3.0  # les sauts glissés enchaînés ne s'emballent pas

var crouching := false
var sliding := false
var cap := CapsuleShape3D.new()
var col := CollisionShape3D.new()
var _was_on_floor := true
var _slide_t := 0.0
var _slide_speed := 0.0  # vitesse au début de la glissade
var _roll := 1.0  # côté où penche la tête, tiré à chaque glissade


func _init() -> void:
	cap.radius = 0.35
	cap.height = STAND_H
	col.shape = cap
	col.position.y = STAND_H / 2


## Marche, accroupi (C) et glissade : s'accroupir en courant fait glisser (on garde la glissade en atterrissant
## accroupi) ; sauter d'une glissade donne un grand élan, qu'on oriente en l'air sans le perdre.
func step(p: Player, delta: float, dir: Vector3, want_crouch: bool, jump: bool, on_floor: bool) -> void:
	var flat := Vector3(p.velocity.x, 0, p.velocity.z)
	if want_crouch and on_floor and not sliding and flat.length() > Player.SPEED * 0.8:
		if not crouching:
			flat *= SLIDE_BOOST
			_start_slide(flat)
		elif not _was_on_floor:
			_start_slide(flat)
	_was_on_floor = on_floor
	crouching = want_crouch or (crouching and not _head_clear(p))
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
	elif on_floor and not jump:
		flat = flat.move_toward(dir * (CROUCH_SPEED if crouching else Player.SPEED), Player.SPEED * 10 * delta)
	else:
		var keep := minf(maxf(flat.length() - AIR_DRAG * delta, Player.SPEED), MAX_SPEED)
		flat = (flat + dir * AIR_ACCEL * delta).limit_length(keep)
	p.velocity.x = flat.x
	p.velocity.z = flat.z
	cap.height = move_toward(cap.height, CROUCH_H if crouching else STAND_H, delta * 6)
	col.position.y = cap.height / 2
	if not p.locked:  # en vue écran, la caméra appartient à ScreenUI
		p.cam.position.y = cap.height - 0.2
		p.cam.rotation.z = lerpf(p.cam.rotation.z, -0.06 * _roll if sliding else 0.0, delta * 8)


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

