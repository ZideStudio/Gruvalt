class_name Dispenser
extends StaticBody3D
## Zone de livraison : colonne droite de la borne (Kiosk). Rien n'y entre : une goulotte en saillie, cernée de bandes
## de danger, fermée par une lourde trappe orange, et un gyrophare au sommet. Les pépites gagnées aux missions
## (Missions.claim) en sortent : gyrophare allumé, la trappe se lève, la goulotte les souffle une à une sur rain_time s,
## comme l'aspistolet (nées devant sa bouche, jamais dedans : elles s'y coinceraient ; vol plané jusque dans la salle),
## dans un jet de poussière, puis se referme. Les objets achetés aussi (deliver : outils, Roombots), un à un, légèrement
## projetés, nés réduits (la goulotte est étroite) puis à leur taille en vol. Rien ne sort tant que le joueur est devant
## un écran (terminal) : la trappe s'ouvre de 1 à 2 s (items.deliver_wait) après qu'il l'a quitté. Le repère ambre
## (Hud.delivery) la désigne dès la commande ; chaque outil sorti a ensuite le sien (Hud.mark_item). Ouverte, le repère du HUD la désigne
## (Hud.delivery). Origine = au sol, la goulotte s'ouvre vers +z local. Construction : DispenserModel.

const CHUTE_Y := 1.12  # milieu de la goulotte
const HOLE := Vector2(0.38, 0.24)  # son ouverture
const DEEP := 0.22  # profondeur de l'ouverture dans la colonne
const HOOD := 0.18  # saillie de la goulotte
const FRONT := Kiosk.D / 2
const OPEN := 0.35  # trappe qui se lève (s)
const SHUT := 0.5  # attente avant de la refermer, la dernière pépite sortie (s)
const AMBER := Color(1.0, 0.6, 0.1)
const SPEED := Vector2(4.0, 5.5)  # vitesse de sortie (m/s)
const REACH := Vector2(1.2, 3.0)  # distance avant d'être tombée d'un mètre (m), comme la portée de l'aspistolet
const ITEM_SPEED := Vector2(2.5, 3.5)  # vitesse de sortie d'un objet (m/s)
const ITEM_GAP := 0.7  # entre deux objets (s)
const ITEM_FREE := 0.4  # l'objet traverse la borne le temps d'en sortir (s)

var world: MineFloor
var sign_label: Label3D
var hood := Node3D.new()  # goulotte, qui tressaute à chaque salve
var hinge := Node3D.new()  # charnière de la trappe, en haut de l'ouverture
var dome: MeshInstance3D
var lamp := OmniLight3D.new()
var puff := CPUParticles3D.new()  # jet de poussière à la sortie
var _batches: Array = []  # [minerai, pépites encore à sortir]
var _rate := 0.0  # pépites par seconde
var _due := 0.0
var _wait := 0.0  # trappe en mouvement : rien ne sort
var _items: Array = []  # objets encore à sortir : ToolItem.kind, ou "roombot"
var _item_due := 0.0
var _shut := true  # trappe fermée : elle s'ouvrira quand le joueur aura quitté l'écran, après _delay
var _delay := 0.0  # attente avant d'ouvrir, hors de l'écran (s)
var _blink := 0.0


func setup(w: MineFloor) -> void:
	world = w
	Kiosk.shell(self, w, Kiosk.TOWER, Vector2(0, CHUTE_Y), HOLE, DEEP, false)
	Kiosk.box(self, Vector3(Kiosk.TOWER.x, Kiosk.TOWER.y, Kiosk.D), Vector3(0, Kiosk.TOWER.y / 2, 0))
	Kiosk.rivets(self, w, Vector2(0, 0.5), Vector2(Kiosk.TOWER.x - 0.12, 0.6))
	DispenserModel.build(self, w)
	sign_label = Kiosk.stencil(self, Vector3(0, CHUTE_Y + HOLE.y / 2 + 0.2, FRONT + 0.004))
	_light(false)
	set_process(false)
	if w.rival.is_empty():
		Settings.changed.connect(_relabel)
	_relabel()


func _relabel() -> void:
	sign_label.text = tr("DELIVERY").to_upper()


## Expulse count pépites de minerai ore, à la suite de celles qui sortent déjà.
func expel(ore: String, count: int) -> void:
	if count <= 0 or not world.rival.is_empty():
		return
	_batches.append([ore, count])
	var left := 0
	for b in _batches:
		left += b[1]
	_rate = maxf(_rate, left / maxf(float(Missions.cfg().rain_time), 0.1))
	_open()


## Livre un objet acheté (outil, "roombot"), à la suite de ce qui sort déjà.
func deliver(kind: String) -> void:
	if not world.rival.is_empty():
		return
	_items.append(kind)
	_open()


## Objet de ce type encore à sortir.
func carries(kind: String) -> bool:
	return kind in _items


func count(kind: String) -> int:
	return _items.count(kind)


func _busy() -> bool:
	return not _batches.is_empty() or not _items.is_empty()


## Livraison en attente : repère sur la borne ; la trappe s'ouvre après un court délai passé hors de l'écran (_process).
func _open() -> void:
	if is_processing():
		return
	set_process(true)
	var wait: Array = Items.cfg().deliver_wait
	_delay = randf_range(float(wait[0]), float(wait[1]))
	world.hud.delivery.point(func(): return to_global(Vector3(0, CHUTE_Y, FRONT + HOOD)))


## Étage libéré livraison ouverte (sauvegarde changée, console) : le repère du HUD, qui survit, ne doit plus nous viser.
func _exit_tree() -> void:
	if is_instance_valid(world.hud) and world.hud.delivery.target.get_object() == self:
		world.hud.delivery.point(Callable())


func _lift() -> void:
	_shut = false
	_wait = OPEN
	_due = 0.0
	_item_due = 0.0
	_light(true)
	world.sfx.at("flap_open", hinge.global_position, -8.0, 0.05)
	hinge.create_tween().tween_property(hinge, "rotation:x", -1.5, OPEN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	world.dust(to_global(Vector3(0, CHUTE_Y, FRONT + HOOD + 0.05)), (RoomSkin.kiosk(world)[0] as Color).lightened(0.4))


func _process(delta: float) -> void:
	if _shut:
		if not world.hud.screen_view:
			_delay -= delta
			if _delay <= 0.0:
				_lift()
		return
	_blink += delta
	lamp.light_energy = 0.4 + 1.4 * absf(sin(_blink * 6.0))  # gyrophare
	puff.emitting = _wait <= 0.0 and _busy()
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0 and not _busy():
			_close()
		return
	if not _busy():
		return
	var shots := 0
	_item_due -= delta
	if not _items.is_empty() and _item_due <= 0.0:
		_item_due = ITEM_GAP
		_shoot_item(_items.pop_front())
		shots += 1
	_due += _rate * delta
	while _due >= 1.0 and not _batches.is_empty():
		_due -= 1.0
		var b: Array = _batches[0]
		_shoot(b[0])
		shots += 1
		b[1] -= 1
		if b[1] <= 0:
			_batches.pop_front()
	if shots > 0 and hood.position.z <= 0.0:
		hood.position.z = 0.012  # la goulotte tressaute à chaque salve
		hood.create_tween().tween_property(hood, "position:z", 0.0, 0.08)
	if not _busy():
		_rate = 0.0
		_wait = SHUT  # puis la trappe se referme (_close)


## Un objet acheté sort de la goulotte, légèrement projeté (Roombot : il rebondit puis se met en route).
func _shoot_item(kind: String) -> void:
	var r := world.rng
	var at := to_global(Vector3(0, CHUTE_Y, FRONT + HOOD + 0.2))
	var vel := global_basis * Vector3(r.randf_range(-0.2, 0.2), r.randf_range(0.25, 0.4), 1.0).normalized() \
		* r.randf_range(ITEM_SPEED.x, ITEM_SPEED.y)
	world.sfx.at("whoosh", at, -10.0, 0.1)
	if kind == "roombot":
		if is_instance_valid(world.roombots):
			world.roombots.launch(at, vel)
		return
	if not is_instance_valid(world.items):
		return
	var it := ToolItem.make(world, kind, GameState.pickaxe)
	it.global_position = at
	it.linear_velocity = vel
	it.angular_velocity = Vector3(r.randf_range(-3, 3), r.randf_range(-3, 3), r.randf_range(-3, 3))
	it.add_collision_exception_with(self)
	get_tree().create_timer(ITEM_FREE, false, true).timeout.connect(func():
		if is_instance_valid(it):
			it.remove_collision_exception_with(self))
	it.pop()
	world.hud.mark_item(it, float(Items.cfg().mark_time))
	if kind == "pickaxe" and GameState.forge_stage == 2:  # forge livrée
		GameState.forge_stage = 0
		GameState.save_game()


## Une pépite soufflée hors de la goulotte, comme par l'aspistolet : née juste devant sa bouche, lancée en éventail
## un peu vers le haut, gravité réduite le temps de couvrir sa portée (Fragment.glide) : elle file loin dans la salle.
func _shoot(ore: String) -> void:
	var r := world.rng
	var at := to_global(Vector3(r.randf_range(-1.0, 1.0) * HOLE.x * 0.25, CHUTE_Y + r.randf_range(-1.0, 1.0) * HOLE.y * 0.15, FRONT + HOOD + 0.05))
	var dir := global_basis * Vector3(r.randf_range(-0.35, 0.35), r.randf_range(0.05, 0.22), 1.0).normalized()
	var speed := r.randf_range(SPEED.x, SPEED.y)
	var f := world.spawn_fragment(ore, Economy.fragment_value(ore, GameState.max_floor), at, dir * speed)
	var reach := r.randf_range(REACH.x, REACH.y)
	var g := 2.0 * speed * speed / (float(ProjectSettings.get_setting("physics/3d/default_gravity")) * reach * reach)
	if f and g < 1.0:
		f.glide(g, reach / speed)
	if r.randf() < 0.2:
		world.sfx.at("whoosh", at, -14.0, 0.15)


func _close() -> void:
	set_process(false)
	_shut = true
	puff.emitting = false
	_light(false)
	world.sfx.at("flap_close", hinge.global_position, -8.0, 0.05)
	world.hud.delivery.point(Callable())
	hinge.create_tween().tween_property(hinge, "rotation:x", 0.0, OPEN).set_trans(Tween.TRANS_SINE)


func _light(busy: bool) -> void:
	dome.material_override = world.material(AMBER, true) if busy else world.material(Color(0.5, 0.3, 0.1))
	lamp.visible = busy
