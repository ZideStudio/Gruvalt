class_name ElevatorExpress
extends Node
## Trajet express (améliorations elevator_down, elevator_up) : au-delà de express_after étages, la cabine fait le
## trajet en express_floors fois la durée d'un étage (selon le niveau du sens : 1, puis 0,5 en phase 2), en accélérant jusqu'au bout (Elevator.ease). Descente : chute
## libre, le joueur décolle jusque sous le plafond (comme ElevatorCrash). Montée : sa vue descend peu à peu, comme
## plaqué au sol, sans qu'il puisse s'accroupir (PlayerMovement.squash). Au freinage, choc : il retombe, tout tremble, flou et vision double brefs.
## Enfant de l'ascenseur le temps du trajet et de l'effet ; l'ascenseur bouge la cabine et lui confie le joueur.

const FLOAT := Vector2(0.12, 0.5)  # descente : part du trajet où le joueur décolle, puis où il touche presque le plafond
const HEADROOM := 0.06  # entre sa tête et le plafond, au plus haut (m)
const PRESS := Vector2(0.03, 0.9)  # montée : part du trajet où sa vue commence à descendre, puis où il est écrasé
const SLAM := 0.12  # au choc, il retombe ou se relève en ce temps (s)
const RIDE_SHAKE := Vector2(0.15, 0.55)  # secousse pendant le trajet, du départ à l'arrivée
const AFTERSHOCK := 1.6  # tremblement qui s'éteint après le choc (s)
const DAZE := 2.0  # flou et vision double qui s'estompent (s)
const WOBBLE := 0.1  # secousse de la caméra en plus de Player.shake, au choc (m)

var e: Elevator
var down := true
var k := 0.0  # avancée du trajet (0 à 1)
var hit := false
var _since := 0.0  # depuis le choc (s)
var _daze := CanvasLayer.new()
var _blur := ShaderMaterial.new()


func _init() -> void:
	process_priority = 100  # après la caméra du joueur (secousse)


## Le trajet de l'étage a à l'étage b est-il express ? Plus de express_after étages, amélioration du sens achetée.
static func due(a: int, b: int) -> bool:
	return absi(b - a) > int(Economy.data.elevator.express_after) and GameState.level(_id(b < a)) > 0


static func _id(going_down: bool) -> String:
	return "elevator_down" if going_down else "elevator_up"


## Durée du trajet de l'étage a à l'étage b (s), sans les portes. Express : express_floors (au niveau de l'amélioration du
## sens) fois celle d'un étage.
static func time(a: int, b: int) -> float:
	var speed := Elevator.SPEED * GameState.value("elevator_speed")
	if not due(a, b):
		return Shaft.trip(a, b) / speed
	var floors: Array = Economy.data.elevator.express_floors
	return float(floors[clampi(GameState.level(_id(b < a)) - 1, 0, floors.size() - 1)]) * Shaft.PACE / speed


## L'express du trajet qui part, null s'il ne l'est pas.
static func start(el: Elevator, from: int, to: int) -> ElevatorExpress:
	if not due(from, to):
		return null
	var x := ElevatorExpress.new()
	x.e = el
	x.down = to < from
	el.add_child(x)
	return x


## Avancée de la cabine selon le temps (0 à 1) : elle accélère jusqu'au choc.
static func ease(t: float) -> float:
	return t * t


## Le joueur suit la cabine (dy) ; en descente il flotte, en montée il est écrasé au sol.
func carry(dy: float, t: float) -> void:
	k = t
	var p := e.world.player
	p.shake(lerpf(RIDE_SHAKE.x, RIDE_SHAKE.y, t))
	if not down:
		p.motion.squash = smoothstep(PRESS.x, PRESS.y, t)
		p.global_position.y += dy
		p.velocity.y = minf(p.velocity.y, 0.0)
		return
	var top := Elevator.HALF.y - PlayerMovement.STAND_H - HEADROOM
	var lift := top * smoothstep(FLOAT.x, FLOAT.y, t) - absf(sin(t * 9.0)) * 0.1 * smoothstep(FLOAT.x, FLOAT.y, t)
	if lift > 0.01:
		p.global_position.y = e.cabin.position.y + lift
		p.velocity.y = 0.0
	else:
		p.global_position.y += dy


## Choc à l'arrivée : bruit, secousse, flou.
func impact() -> void:
	hit = true
	var w := e.world
	var at := e.cabin.global_position + Vector3.UP
	w.player.shake(1.0)
	if down:
		w.player.velocity.y = -8.0  # retombe d'un coup du plafond
	w.sfx.at("land", at, 6.0, 0.05)
	w.sfx.hit(Sfx.HITS, at)
	var sh := Shader.new()
	sh.code = SurfaceShaders.DAZE
	_blur.shader = sh
	var rect := ColorRect.new()
	rect.material = _blur
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_daze.layer = 0  # au-dessus de la 3D et du post-traitement, sous le HUD
	_daze.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_daze)


func _process(delta: float) -> void:
	if not hit:
		return
	_since += delta
	var p := e.world.player
	p.motion.squash = 0.0 if down else 1.0 - smoothstep(0.0, SLAM * 4.0, _since)
	p.shake(clampf(1.0 - _since / AFTERSHOCK, 0.0, 1.0))
	var daze := 1.0 - smoothstep(0.0, DAZE, _since)
	_blur.set_shader_parameter("amount", daze * 0.6)
	_daze.visible = daze > 0.01
	if Settings.get_value("shake"):
		var s := WOBBLE * pow(clampf(1.0 - _since / AFTERSHOCK, 0.0, 1.0), 2.0)
		p.cam.h_offset += randf_range(-s, s)
		p.cam.v_offset += randf_range(-s, s)
	if _since >= maxf(AFTERSHOCK, DAZE):
		p.motion.squash = 0.0
		queue_free()


## Trajet interrompu (étage rechargé, partie quittée) : le joueur est relâché.
func _exit_tree() -> void:
	if is_instance_valid(e) and is_instance_valid(e.world) and is_instance_valid(e.world.player):
		e.world.player.motion.squash = 0.0
