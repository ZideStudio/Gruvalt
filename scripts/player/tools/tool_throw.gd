class_name ToolThrow
extends Node
## Lancer de l'outil en main (touche « throw », A en AZERTY par défaut) : maintenue, la force monte de throw_speed[0] à [1] en
## throw_charge s (arc autour du réticule, ThrowCharge) ; relâchée, l'outil part dans l'axe de la vue avec l'élan du
## joueur, un peu de travers et plus ou moins vite au hasard (throw_spread, throw_jitter), en culbutant, et son
## emplacement disparaît jusqu'à ce qu'on le ramasse (ToolItem) ; le dernier outil choisi revient en main. Pas au 0
## (pas d'Items).

const AHEAD := 0.6  # l'outil naît devant la caméra, en deçà d'un mur visé (m)

var p: Player
var _hold := -1.0  # durée de la touche tenue (s) ; négatif : rien en charge


func _physics_process(delta: float) -> void:
	var ok := _can()
	if _hold < 0.0:
		if ok and Input.is_action_just_pressed("throw"):
			_hold = 0.0
	elif not ok:
		_hold = -1.0
	elif Input.is_action_pressed("throw"):
		_hold += delta
	else:
		_throw()
		_hold = -1.0
	p.hud.charge.amount = _power() if _hold >= 0.0 else -1.0  # ne redessine que si la charge change


func _can() -> bool:
	return not p.tool in [Player.Tool.NONE, Player.Tool.SCREWDRIVER, Player.Tool.FUSE] and p.deploy.steady() and not p.snacker.eating and not p.locked and p.cramp <= 0.0 and not p.menu_open and not is_instance_valid(p.grabbed) \
		and not p.pointer.is_valid() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and is_instance_valid(p.world.items)


func _power() -> float:
	return clampf(_hold / maxf(float(Items.cfg().throw_charge), 0.01), 0.0, 1.0)


func _throw() -> void:
	var id := Player.id_of(p.tool)
	var slot_id := p.slot if p.tool == Player.Tool.PANINI else id
	var k := _power()
	var speeds: Array = Items.cfg().throw_speed
	var fwd := -p.cam.global_basis.z
	var spread := float(Items.cfg().throw_spread)
	var aim := fwd.rotated(p.cam.global_basis.x, randf_range(-spread, spread)).rotated(Vector3.UP, randf_range(-spread, spread))
	var jitter := float(Items.cfg().throw_jitter)
	var from := p.cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * AHEAD, 1)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	var dist: float = maxf(from.distance_to(hit.position) - 0.3, 0.0) if hit else AHEAD
	var it := ToolItem.make(p.world, id, GameState.pickaxe)
	it.global_position = from + fwd * dist + Vector3.DOWN * 0.15
	it.global_basis = p.cam.global_basis
	it.linear_velocity = aim * lerpf(float(speeds[0]), float(speeds[1]), k) * randf_range(1.0 - jitter, 1.0 + jitter) + p.velocity
	it.angular_velocity = p.cam.global_basis.x * -lerpf(2.0, 9.0, k) * randf_range(0.7, 1.3) \
		+ Vector3(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))  # culbute vers l'avant, de biais
	GameState.carry(slot_id, false)
	p.slot = ""
	_next()
	p.world.sfx.at("whoosh", it.global_position, lerpf(-16.0, -6.0, k), 0.1)


## Après un lancer : en main, le dernier outil choisi qu'on a encore sur soi (sinon le premier), ou rien.
func _next() -> void:
	var left := p.unlocked_tools()
	var pick: Array = p.recent.filter(func(t): return t != p.tool and left.has(t))
	if pick.is_empty():
		pick = left
	p.tool = Player.Tool.NONE
	p.deploy.drop()  # l'outil lancé quitte la main d'un coup
	if pick.is_empty():
		p.empty_hands()
	else:
		p.equip(pick[0])
