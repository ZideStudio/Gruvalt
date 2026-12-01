class_name StorageCollector
extends StaticBody3D
## Collecteur de stockage : colonne gauche de la borne (Kiosk), acier sarcelle, bouche aspirante à hauteur d'homme,
## profonde : au fond, un ventilateur cerné d'une lueur cyan ; devant, la poussière qui s'y engouffre quand le joueur
## approche. Les pépites qu'on y envoie (aspirateur, gants) rejoignent le stockage personnel, où puisent les achats
## du terminal ; le grand écran l'affiche. Origine = au sol, la bouche s'ouvre vers +z local. Hors service pendant un
## boss (set_powered) : il n'aspire plus, ventilateur arrêté, voyant rouge.

const MOUTH := Vector2(0.42, 0.26)
const MOUTH_Y := 1.3
const DEEP := 0.45  # profondeur de la bouche
const FRONT := Kiosk.D / 2  # face avant, celle de la bouche
const HALF := Kiosk.TOWER.x / 2
const PULL := 1.1  # profondeur de la zone d'aspiration devant la bouche
const NEAR := 5.0  # le joueur plus près que ça (m) : la poussière s'engouffre
const SPIN := 9.0  # vitesse du ventilateur (rad/s)

var world: MineFloor
var suck: Area3D
var sign_label: Label3D
var led := StandardMaterial3D.new()
var head := Node3D.new()  # cadre de la bouche, qui tressaute à chaque pépite avalée
var mouth: Area3D
var powered := true
var _glow := 0.0
var _stuck := {}  # pépite → frames passées freinée contre lui (au-delà de Collector.SLIP : elle le traverse)
var _fan := Node3D.new()
var _draft := CPUParticles3D.new()


func setup(w: MineFloor) -> void:
	world = w
	Kiosk.shell(self, w, Kiosk.TOWER, Vector2(0, MOUTH_Y), MOUTH, DEEP, false)
	Kiosk.box(self, Vector3(Kiosk.TOWER.x, Kiosk.TOWER.y, Kiosk.D), Vector3(0, Kiosk.TOWER.y / 2, 0))
	Kiosk.rivets(self, w, Vector2(0, 0.55), Vector2(Kiosk.TOWER.x - 0.12, 0.7))
	_build_mouth(w)
	set_powered(true)
	mouth = _area(Vector3(MOUTH.x + 0.12, MOUTH.y + 0.14, 0.32), Vector3(0, MOUTH_Y, FRONT + 0.12))
	mouth.collision_mask |= ToolItem.LAYER  # un outil jeté dedans est avalé, jamais attiré (lourd)
	mouth.body_entered.connect(_on_body_entered)
	suck = _area(Vector3(MOUTH.x + 0.5, MOUTH.y + 0.6, PULL), Vector3(0, MOUTH_Y, FRONT + PULL / 2))
	if not w.rival.is_empty():  # salle voisine : décor
		set_process(false)
		set_physics_process(false)
		return
	Settings.changed.connect(_relabel)


## Cadre jaune, voyant et enseigne (sous head, qui tressaute), ventilateur au fond, poussière aspirée.
func _build_mouth(w: MineFloor) -> void:
	head.position.y = MOUTH_Y
	add_child(head)
	Kiosk.frame(head, Vector2.ZERO, MOUTH + Vector2(0.01, 0.01), 0.035, RoomSkin.trim(w))
	for n in head.get_children():
		if n is MeshInstance3D:
			n.set_meta("skin_trim", true)  # RoomSkin.refresh le recolore
	var dot := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.022
	sm.height = 0.044
	dot.mesh = sm
	dot.material_override = led
	dot.position = Vector3(MOUTH.x / 2 + 0.07, MOUTH.y / 2 + 0.03, FRONT + 0.012)
	head.add_child(dot)
	led.emission_enabled = true
	sign_label = Kiosk.stencil(head, Vector3(0, MOUTH.y / 2 + 0.13, FRONT + 0.004))
	_fan.position = Vector3(0, MOUTH_Y, FRONT - DEEP + 0.03)
	add_child(_fan)
	var ring := w.material(Color(0.25, 0.85, 0.95), true)
	for s in [-1, 1]:  # lueur cyan autour du ventilateur
		Kiosk.mesh(self, Vector3(MOUTH.x - 0.06, 0.012, 0.01), Vector3(0, MOUTH_Y + s * (MOUTH.y / 2 - 0.03), FRONT - DEEP + 0.008), ring)
	var blade := w.material(Color(0.2, 0.23, 0.24))
	for k in 4:
		var b := Kiosk.mesh(_fan, Vector3(0.2, 0.04, 0.01), Vector3.ZERO, blade)
		b.rotation = Vector3(0.35, 0, k * PI / 4)  # pales vrillées
	Kiosk.mesh(_fan, Vector3(0.05, 0.05, 0.02), Vector3(0, 0, 0.01), w.material(Kiosk.METAL.lightened(0.2)))
	var dm := BoxMesh.new()
	dm.size = Vector3.ONE * 0.014
	_draft.mesh = dm
	_draft.material_override = w.material(Color(0.6, 0.62, 0.62))
	_draft.amount = 22
	_draft.lifetime = 0.45
	_draft.emitting = false
	_draft.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_draft.emission_box_extents = Vector3(MOUTH.x / 2 + 0.15, MOUTH.y / 2 + 0.12, 0.08)
	_draft.direction = Vector3(0, 0, -1)
	_draft.spread = 8
	_draft.gravity = Vector3.ZERO
	_draft.initial_velocity_min = 1.1
	_draft.initial_velocity_max = 1.7
	_draft.position = Vector3(0, MOUTH_Y, FRONT + 0.6)
	add_child(_draft)
	w.look.detail(_draft, 2)


## Milieu de la bouche, dans le monde (repère du tutoriel).
func mouth_point() -> Vector3:
	return to_global(Vector3(0, MOUTH_Y, FRONT))


func _relabel() -> void:
	sign_label.text = tr("STORAGE").to_upper() if powered else tr("OUT_OF_ORDER").to_upper()


## Hors service (boss) : bouche et aspiration coupées, voyant rouge, panneau « hors service ».
func set_powered(on: bool) -> void:
	powered = on
	if mouth:
		mouth.set_deferred("monitoring", on)  # appelé parfois au milieu d'un pas physique
		suck.set_deferred("monitoring", on)
	set_physics_process(on)
	var c := Color(0.3, 0.9, 1.0) if on else Color(1.0, 0.15, 0.1)
	led.albedo_color = c
	led.emission = c
	_relabel()


func _area(size: Vector3, pos: Vector3) -> Area3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Fragment.LAYER
	area.add_child(col)
	add_child(area)
	return area


## Les pépites devant la bouche y sont tirées, sauf celles que le joueur porte ou aspire ; avec la puissance du
## collecteur (switch du terminal), aussi celles à sa portée, comme lui.
func _physics_process(_delta: float) -> void:
	var near := suck.get_overlapping_bodies()
	var power := GameState.value("collector_power") if GameState.pull_storage else 0.0
	if near.is_empty() and power <= 0.0:
		_stuck.clear()
		return
	var target := mouth_point()
	var speed: float = Economy.data.storage_speed * (1.0 + power * Economy.data.collector_speed_bonus)
	var frame := Engine.get_physics_frames()
	var bodies: Array = near
	if power > 0.0:
		var span: float = world.collector.span
		bodies = world.pool.filter(func(f: Fragment) -> bool:
			var d := f.global_position.distance_to(target)
			return power >= 1.0 or d < power * span or near.has(f))
	var stuck := {}
	for body in bodies:
		var f := body as Fragment
		if f == null or not f.active or f in world.player.held or frame - f.claimed < 3:
			continue
		var to := target - f.global_position
		if absf(to.y) > MineFloor.HEIGHT:
			continue
		var d := to.length()
		var n: int = _stuck.get(f, 0)
		if n >= Collector.SLIP or (d < 1.5 and f.linear_velocity.length() < speed * 0.3):
			n += 1
			if n == Collector.SLIP:  # coincée malgré tout : elle traverse la poubelle jusqu'à la bouche
				f.slip(self, Collector.SLIP * 3.0 / Engine.physics_ticks_per_second)
			if n < Collector.SLIP * 4:
				stuck[f] = n
		var e := _entry(to_local(f.global_position)) if n < Collector.SLIP and d < 2.0 else Vector3.INF
		if e != Vector3.INF:
			to = to_global(e) - f.global_position
		elif d > 2.0:  # de loin, viser plus haut : par-dessus les blocs
			to.y += minf(d * Collector.LIFT, 3.0)
		f.linear_velocity = to.normalized() * speed
		f.pulled = frame  # le collecteur de vente la laisse
		f.towed = frame
	_stuck = stuck


## Pépite proche mais pas en face de la bouche (sur la tête, à côté, au pied de la cuve) : elle vise d'abord le
## devant de la bouche, à sa hauteur, et glisse le long de la poubelle au lieu de s'y coincer. Vector3.INF : tout
## droit. p et le point rendu : position locale.
func _entry(p: Vector3) -> Vector3:
	var front := FRONT
	if p.z > front + 1.0 or absf(p.x) > HALF + 0.8:
		return Vector3.INF
	var e := Vector3(clampf(p.x, -MOUTH.x / 2, MOUTH.x / 2), clampf(p.y, MOUTH_Y - MOUTH.y / 2, MOUTH_Y + MOUTH.y / 2), front + 0.2)
	if absf(e.x - p.x) < 0.01 and absf(e.y - p.y) < 0.01:
		return Vector3.INF
	return e


func _process(delta: float) -> void:
	_glow = maxf(_glow - delta, 0.0)
	led.emission_energy_multiplier = 0.8 + _glow * 12.0
	var near := powered and world.player.global_position.distance_to(global_position) < NEAR
	if _draft.emitting != near:
		_draft.emitting = near
	if powered:
		_fan.rotation.z += delta * SPIN * (1.0 + _glow * 6.0)  # s'emballe à chaque pépite avalée


func _on_body_entered(body: Node3D) -> void:
	var it := body as ToolItem
	if it and not it.gone:  # rendu par l'extracteur (Items)
		it.gone = true
		world.sfx.at("whoosh", it.global_position, -8.0, 0.1)
		world.dust(it.global_position, Color(0.45, 0.44, 0.42))
		_swallow.call_deferred(it)
		return
	var f := body as Fragment
	if f == null or not f.active:
		return
	f.active = false
	GameState.deposit(f.mat, f.value)
	GameState.happened.emit("store")
	GameState.journal.record("store", f.mat)
	world.sfx.at("whoosh", f.global_position, -14.0, 0.1)
	world.dust(f.global_position, Economy.color(f.mat))
	_engulf.call_deferred(f, Economy.color(f.mat))
	_glow = 0.25
	head.position.y = MOUTH_Y + 0.015
	head.create_tween().tween_property(head, "position:y", MOUTH_Y, 0.12)


## Après les contacts : la pépite file au fond de la bouche.
func _engulf(f: Fragment, c: Color) -> void:
	Engulf.of(world).fragment(f, c, throat(f.global_position, false))


func _swallow(it: ToolItem) -> void:
	if is_instance_valid(it):
		Engulf.of(world).item(it, throat(it.global_position, true), func(): _glow = 0.6)  # le ventilateur s'emballe


## Chemin d'avalement (Engulf) de ce qui entre en p (global) : [entrée, fond devant le ventilateur, hauteur de
## l'ouverture]. Un outil vise le centre ; les pépites, chacune en face d'elle.
func throat(p: Vector3, center: bool) -> Array:
	var l := to_local(p)
	var x := 0.0 if center else clampf(l.x, -MOUTH.x * 0.25, MOUTH.x * 0.25)
	var y := MOUTH_Y if center else clampf(l.y, MOUTH_Y - MOUTH.y * 0.25, MOUTH_Y + MOUTH.y * 0.25)
	return [to_global(Vector3(x, y, FRONT)), to_global(Vector3(x, y, FRONT - DEEP + 0.08)), MOUTH.y]
