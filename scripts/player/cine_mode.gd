class_name CineMode
extends RefCounted
## Mode cinématique (console : `cine`, mode dev seulement, jamais sauvegardé) pour filmer : regard lissé (la souris
## donne une cible que la vue rattrape, à la Minecraft), marche lente aux départs doux ; double saut : vol libre sans
## collision (traverse sol, plafond et murs), refait pour retomber ; pas d'ombre du joueur (PlayerShadow.vanish).
## Réglages de tournage, pas d'équilibrage : ici.

const LOOK_SMOOTH := 7.0  # vitesse à laquelle la vue rattrape la souris (par seconde)
const PACE := 0.4  # marche ralentie
const ACCEL := 5.0  # départs et arrêts adoucis, au sol (m/s²)
const FLY_SPEED := 3.0  # vol (m/s)
const FLY_ACCEL := 4.0  # (m/s²)
const SPRINT := 3.0  # Maj maintenue : vitesse de marche et de vol multipliée (touche physique, mode dev : pas d'action)
const DOUBLE_TAP := 0.3  # deux appuis de saut plus rapprochés : vol basculé (s)

var on := false
var flying := false
var look := Vector2.ZERO  # rotation de la souris pas encore rendue à la vue (lacet, tangage)
var _tap := -1.0  # moment du dernier appui de saut (s)
var _mask := 0  # calques heurtés avant le vol


func toggle(p: Player, want: bool) -> void:
	if not want:
		land(p)
		look = Vector2.ZERO
	on = want
	p.shadow.vanish(want)


## Vitesse de marche relative.
func pace() -> float:
	return PACE * boost() if on else 1.0


## Maj maintenue : sprint.
func boost() -> float:
	return SPRINT if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0


## Souris : la vue suivra, lissée (smooth).
func aim(d: Vector2) -> void:
	look += d


## Par image : la vue rattrape la souris d'une part qui ne dépend pas de la cadence.
func smooth(p: Player, delta: float) -> void:
	if look == Vector2.ZERO:
		return
	var step := look * (1.0 - exp(-delta * LOOK_SMOOTH))
	if look.length() < 0.0001:
		step = look
	look -= step
	p.rotate_y(-step.x)
	p.cam.rotation.x = clampf(p.cam.rotation.x - step.y, -1.5, 1.5)


## Appui de saut : le second, assez proche du premier, bascule le vol (pas pendant le vol d'une épreuve).
func tap(p: Player) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _tap > DOUBLE_TAP:
		_tap = now
		return
	_tap = -1.0
	if flying:
		land(p)
	elif not p.drive.is_valid():
		flying = true
		_mask = p.collision_mask
		p.collision_mask = 0
		p.motion.crouching = false
		p.motion.sliding = false
		p.velocity = Vector3.ZERO


## Fin du vol : collisions rendues, chute libre.
func land(p: Player) -> void:
	if not flying:
		return
	flying = false
	p.collision_mask = _mask
	p.velocity = Vector3.ZERO


## Vol : à plat dans le repère du regard (lacet), saut pour monter, accroupi pour descendre, ni gravité ni collision.
func fly(p: Player, delta: float) -> void:
	if p.drive.is_valid():  # une épreuve prend le vol
		land(p)
		return
	var v := Vector2.ZERO
	var lift := 0.0
	if not p.locked and not p.menu_open:
		v = Input.get_vector("left", "right", "forward", "back")
		lift = Input.get_action_strength("jump") - Input.get_action_strength("crouch")
	var want := (p.global_basis * Vector3(v.x, 0, v.y) + Vector3.UP * lift).limit_length(1.0) * FLY_SPEED * boost()
	p.velocity = p.velocity.move_toward(want, FLY_ACCEL * boost() * delta)
