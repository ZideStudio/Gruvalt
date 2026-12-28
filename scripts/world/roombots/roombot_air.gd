class_name RoombotAir
extends RefCounted
## Un Roombot en l'air (un par robot) : largué par la livraison, éjecté par un bloc, frappé à la pioche, ou sautant hors
## de ce qui le retient (RoombotEscape). Il culbute, traverse tout un moment, rebondit au sol de moins en moins haut,
## puis se pose à plat.

const BOUNCE := 0.5  # part de la vitesse gardée à chaque rebond
const SETTLE := 1.8  # en deçà (m/s), il ne rebondit plus : posé
const EJECT := Vector2(9.0, 6.0)  # éjection par un bloc : vitesse horizontale, verticale (m/s)
const GHOST := 0.4  # éjecté : traverse tout ce temps, pour sortir de la grille (s)
const HOP := 1.1  # durée d'un saut hors de ce qui le retient (s)

var bot: Roombot
var _ghost := 0.0
var _spin := Vector3.ZERO  # culbute (axe × vitesse)
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


## Sorti de la livraison (Dispenser) : né réduit dans la goulotte, il grandit en vol, culbute, rebondit puis se pose.
func launch(at: Vector3, vel: Vector3) -> void:
	bot.global_position = at
	bot.state = Roombot.State.AIR
	bot.velocity = vel
	_tumble(3.0)
	_ghost = 0.3  # le temps de quitter la borne
	bot.collision_mask = 0
	var model := bot.model
	model.scale = Vector3.ONE * 0.3
	model.create_tween().tween_property(model, "scale", Vector3.ONE, ToolItem.GROW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Un bloc lui tombe dessus : projeté hors de la grille, en culbutant.
func eject(out: Vector3) -> void:
	if bot.state == Roombot.State.AIR and _ghost > 0.0:
		return
	bot.state = Roombot.State.AIR
	bot.velocity = out * EJECT.x + Vector3.UP * EJECT.y
	_ghost = GHOST
	bot.collision_mask = 0
	_tumble(9.0)
	bot.w.sfx.at("land", bot.global_position, -8.0, 0.15)


## Saut par-dessus ce qui le retient, jusqu'en to (xz de l'étage) : il traverse tout pendant la montée et presque
## toute la descente.
func hop(to: Vector2) -> void:
	var p := bot.global_position - bot.w.level.global_position
	var d := to - Vector2(p.x, p.z)
	bot.state = Roombot.State.AIR
	bot.target = null
	bot.velocity = Vector3(d.x, 0, d.y) / HOP + Vector3.UP * _gravity * HOP / 2
	_ghost = HOP * 0.8
	bot.collision_mask = 0
	_tumble(4.0)
	bot.w.sfx.at("whoosh", bot.global_position, -10.0, 0.15)


## Frappé à la pioche : petit bond à l'écart du joueur.
func bonk(_at: Vector3) -> void:
	if bot.state == Roombot.State.AIR or bot.state == Roombot.State.WAIT:
		return
	var away := bot.global_position - bot.w.player.global_position
	away.y = 0.0
	bot.state = Roombot.State.AIR
	bot.velocity = away.normalized() * 2.5 + Vector3.UP * 3.5
	_tumble(4.0)
	bot.w.sfx.at("clink", bot.global_position, -4.0, 0.15)


func fly(delta: float) -> void:
	bot.velocity.y -= _gravity * delta
	if _spin != Vector3.ZERO:
		bot.model.rotate(_spin.normalized(), _spin.length() * delta)
	if _ghost > 0.0:
		_ghost -= delta
		bot.global_position += bot.velocity * delta
		if _ghost <= 0.0:
			bot.collision_mask = 1 | Roombot.LAYER
		return
	var hit := bot.move_and_collide(bot.velocity * delta)
	if bot.global_position.y < bot.w.level.global_position.y - 3.0:  # passé à travers le sol : remis à sa place
		bot.park(bot.fleet.slot(bot))
		_land()
		return
	if hit == null:
		return
	var n := hit.get_normal()
	if n.y < 0.6:  # mur
		bot.velocity = bot.velocity.bounce(n)
		bot.velocity.x *= BOUNCE
		bot.velocity.z *= BOUNCE
		return
	if -bot.velocity.y > SETTLE:
		bot.velocity.y = -bot.velocity.y * BOUNCE
		bot.velocity.x *= 0.7
		bot.velocity.z *= 0.7
		_spin *= 0.6
		bot.w.sfx.at("land", bot.global_position, -18.0, 0.2)
		return
	_land()


func _land() -> void:
	bot.landed()
	_spin = Vector3.ZERO
	bot.model.create_tween().tween_property(bot.model, "quaternion", Quaternion.IDENTITY, 0.25)


func _tumble(rate: float) -> void:
	_spin = Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)).normalized() * rate
