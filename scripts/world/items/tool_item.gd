class_name ToolItem
extends RigidBody3D
## Outil posé dans le monde (pioche, seau, aspistolet) : jeté (ToolThrow), sorti de la livraison (Dispenser), rendu par
## l'extracteur ou en vol vers le stockage (Items). Lourd : aucune aspiration ne l'attire ; entré dans la bouche d'un
## collecteur, son modèle y file en noircissant (Engulf) et Items le rend par l'extracteur, qui le lâche au-dessus des
## blocs : il rebondit alors jusqu'à sortir du carré des croix (bounce_out). Ramassé au réticule (E ou action principale) :
## de retour dans son emplacement, en main. Modèle : celui de la main copié sans script (seau et aspistolet tels qu'ils
## sont, contenu compris ; la pioche à la couleur de son palier), mis à sa taille au sol, au skin porté (Cosmetics :
## reskin le rhabille s'il change ; l'aura de la main, ToolAura, ne suit pas).

const LAYER := 64
const LENGTH := {"pickaxe": 1.125, "bucket": 0.68, "vacuum": 0.75, "panini": Snack.LENGTH, "screwdriver": 0.5, "fuse": 0.25}  # plus grand côté au sol (m) : grossis, lisibles de loin
const GROW := 0.25  # sorti réduit de la goulotte, il reprend sa taille (s)
const GHOST := 0.22  # écrasé : traverse les blocs qui l'écrasent le temps d'en sortir (s)
const THUD := 2.0  # choc audible (m/s)
const HOPS := 8  # rebonds au plus pour quitter le carré des croix
const HOP_UP := 3.5  # élan vertical d'un rebond (m/s)
const PAST := 0.6  # il vise d'autant au-delà du bord du carré (m)

static var _bouncy: PhysicsMaterial

var w: MineFloor
var kind := ""
var tier := 0  # pioche : son palier (l'ancienne, rendue à la forge, a celui d'avant GameState.pickaxe)
var gone := false  # ramassé, avalé : plus là pour Items
var model := Node3D.new()  # mis à l'échelle, centré sur le corps (Engulf l'emmène quand il est avalé)
var _size := 1.0
var _thud := 0.0
var _escape := 0.0  # demi-côté du carré des croix à quitter (rendu par l'extracteur) ; 0 : rien
var _hops := 0
var _kick := 0.0  # depuis le dernier rebond voulu (s, à rebours)


## Nouvel outil de type k (palier t pour la pioche), dans les objets de la salle (Items), à placer par l'appelant. Au
## 0, sans objets de salle (ToolStrip : aspiré par les bouches de la cabine) : sous l'étage.
static func make(world: MineFloor, k: String, t: int) -> ToolItem:
	var it := ToolItem.new()
	it.w = world
	it.kind = k
	it.tier = t
	it._build()
	(world.items if is_instance_valid(world.items) and not is_instance_valid(world.outdoors) else world.level).add_child(it)
	return it


func _build() -> void:
	collision_layer = LAYER
	collision_mask = 1 | LAYER
	mass = float(Economy.data.items.mass)
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_hit)
	var m := model_of(w, kind, tier)
	model.add_child(m)
	add_child(model)
	var box := bounds(m)
	_size = LENGTH[kind] / maxf(box.get_longest_axis_size(), 0.01)
	m.position = -box.get_center()
	model.scale = Vector3.ONE * _size
	var shape := BoxShape3D.new()
	shape.size = (box.size * _size).max(Vector3.ONE * 0.06)
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)


## Modèle d'un outil (k : « pickaxe », « bucket », « vacuum », « panini »), copié de la main sans script, sans ses
## sons, particules, lampes ni aura, repère remis à zéro : celui posé au sol, et celui que tient un hologramme.
static func model_of(world: MineFloor, k: String, t: int) -> Node3D:
	var m: Node3D
	match k:
		"panini":
			m = Snack.model(world)
		"bucket":
			m = world.player.bucket.duplicate(0)  # sans script ni signaux : les maillages seuls
		"vacuum":
			m = world.player.vac.duplicate(0)
		"screwdriver":  # aspiré au 0 (ToolStrip)
			m = world.player.driver.duplicate(0)
		"fuse":
			m = FuseHolder.cartridge(world, "good", false, 1)
		_:
			m = Pickaxe.model(world, Color.html(Economy.pickaxe(t).color), Cosmetics.worn("pickaxe"))
	for n in m.find_children("*", "", true, false):  # sons et particules de la main : ni au sol, ni en hologramme
		if n is AudioStreamPlayer3D or n is GPUParticles3D or n is CPUParticles3D or n is Light3D or n.has_meta(ToolAura.META):
			n.get_parent().remove_child(n)
			n.free()
	m.transform = Transform3D.IDENTITY
	m.visible = true
	return m


## Skin porté changé : la copie prend ses couleurs.
func reskin() -> void:
	if kind in ["panini", "screwdriver", "fuse"]:
		return
	var m := model.get_child(0) as Node3D
	if kind == "pickaxe":
		Pickaxe.paint(w, m, Color.html(Economy.pickaxe(tier).color), Cosmetics.worn("pickaxe"))
	else:
		SkinPalettes.dress(w, m, kind)


## Boîte englobante des maillages de root, dans son repère.
static func bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != root:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b: AABB = xf * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Sorti de la goulotte : réduit, il grandit en vol.
func pop() -> void:
	model.scale = Vector3.ONE * _size * 0.3
	create_tween().tween_property(model, "scale", Vector3.ONE * _size, GROW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func interact() -> void:
	if gone:
		return
	gone = true
	var p := w.player
	if kind == "panini":  # il va dans le premier emplacement libre (sinon il reste là)
		if not p.snacker.take():
			gone = false
			return
		w.sfx.at("pick", global_position, -6.0, 0.1)
		queue_free()
		return
	GameState.carry(kind, true)
	if kind == "pickaxe":
		p.pick.refresh()
	p.tool = Player.Tool.NONE
	p.equip(Player.TOOL_IDS[kind])
	w.sfx.at("pick", global_position, -6.0, 0.1)
	queue_free()


func hint() -> String:
	return tr("PICK_UP_" + kind.to_upper())


## Rendu par l'extracteur au-dessus de la grille : il rebondit de bloc en bloc jusqu'à sortir du carré des croix
## (demi-côté half, centré sur l'étage), pour ne pas rester coincé là-haut.
func bounce_out(half: float) -> void:
	if _bouncy == null:
		_bouncy = PhysicsMaterial.new()
		_bouncy.bounce = 0.45
		_bouncy.friction = 0.5
	_escape = half
	_hops = 0
	can_sleep = false
	physics_material_override = _bouncy


## Un rebond vers le bord le plus proche dans l'axe du centre, assez long pour retomber hors du carré ; dehors (ou
## trop de rebonds), il se pose.
func _hop() -> void:
	var p := global_position - w.level.global_position
	var flat := Vector2(p.x, p.z)
	if absf(flat.x) > _escape or absf(flat.y) > _escape or _hops >= HOPS:
		_escape = 0.0
		can_sleep = true
		physics_material_override = null
		return
	_hops += 1
	_kick = 0.3
	var dir := flat.normalized() if flat.length() > 0.1 else Vector2.from_angle(randf() * TAU)
	var edge := minf((_escape - signf(dir.x) * flat.x) / maxf(absf(dir.x), 0.01),
		(_escape - signf(dir.y) * flat.y) / maxf(absf(dir.y), 0.01))
	var air := 2.0 * HOP_UP / float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	linear_velocity = Vector3(dir.x, 0, dir.y) * clampf((edge + PAST) / air, 1.0, 5.0) + Vector3.UP * HOP_UP
	angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	w.sfx.at("land", global_position, -16.0, 0.2)


## Écrasé sous un bloc : projeté comme les pépites (BlockFall), à travers les blocs frais le temps d'en sortir.
func fling(vel: Vector3, through: Array) -> void:
	for body in through:
		if is_instance_valid(body):
			add_collision_exception_with(body)
	linear_velocity = vel
	angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	get_tree().create_timer(GHOST, false, true).timeout.connect(func():
		for body in through:
			if is_instance_valid(body):
				remove_collision_exception_with(body))


## Vol guidé jusqu'en to (forge : devant la bouche du stockage), en cloche, en time s, puis avalé le long de path
## (StorageCollector.throat, Engulf) ; done ensuite.
func fly_to(to: Vector3, path: Array, time: float, done: Callable) -> void:
	gone = true  # en route : plus ramassable
	freeze = true
	collision_layer = 0
	collision_mask = 0
	var from := global_position
	var top := (from + to) / 2 + Vector3.UP * (0.6 + from.distance_to(to) * 0.15)
	var t := create_tween()
	t.tween_method(func(k: float): global_position = from.lerp(top, k).lerp(top.lerp(to, k), k), 0.0, 1.0, time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(model, "rotation", Vector3(TAU * 2, TAU, 0), time)
	t.tween_callback(func():
		w.sfx.at("whoosh", to, -8.0, 0.1)
		Engulf.of(w).item(self, path, done, (to - top).normalized() * from.distance_to(to) / time * 1.5))


func _physics_process(delta: float) -> void:
	_thud -= delta
	_kick -= delta
	if _escape > 0.0 and _kick <= 0.0 and not freeze and linear_velocity.length() < 0.5:  # posé sur un bloc
		_hop()
	if not freeze and global_position.y < w.level.global_position.y - 3.0:  # passé à travers le sol : perdu
		gone = true
		queue_free()


func _hit(_body: Node) -> void:
	if _escape > 0.0 and _kick <= 0.0:
		_hop.call_deferred()  # pas pendant le calcul des contacts
		return
	if _thud <= 0.0 and linear_velocity.length() > THUD:
		_thud = 0.15
		w.sfx.at("land", global_position, -20.0, 0.2)
