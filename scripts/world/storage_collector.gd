class_name StorageCollector
extends StaticBody3D
## Collecteur de stockage, à côté du terminal : une poubelle d'acier sarcelle, plus petite que le collecteur de
## vente, dont la bouche aspirante est à hauteur d'homme. Les pépites qu'on y envoie (aspirateur, gants) rejoignent
## le stockage personnel, où puisent les achats du terminal ; le grand écran l'affiche. Origine = au sol, la bouche
## s'ouvre vers +z local. Hors service pendant un boss (set_powered) : il n'aspire plus, voyant rouge.

const R := 0.36  # rayon de la cuve
const H := 1.15  # hauteur de la cuve
const HEAD := Vector3(0.7, 0.52, 0.62)  # tête qui porte la bouche, posée sur la cuve
const MOUTH := Vector2(0.46, 0.24)  # ouverture, sur la face avant de la tête
const MOUTH_Y := H + HEAD.y / 2  # milieu de la bouche (~1,4 m)
const PULL := 1.1  # profondeur de la zone d'aspiration devant la bouche

var world: MineFloor
var suck: Area3D
var sign_label := Label3D.new()
var led := StandardMaterial3D.new()
var head := Node3D.new()  # tête, qui tressaute à chaque pépite avalée
var mouth: Area3D
var powered := true
var _glow := 0.0
var _stuck := {}  # pépite → frames passées freinée contre lui (au-delà de Collector.SLIP : elle le traverse)


func setup(w: MineFloor) -> void:
	world = w
	var paint := w.surface("iron", Color(0.11, 0.3, 0.31))
	var dark := w.material(Color(0.07, 0.08, 0.09))
	var trim := w.material(Color(0.85, 0.65, 0.12))
	_cylinder(R + 0.03, R + 0.03, 0.07, 0.035, dark, self)  # socle
	_cylinder(R, R - 0.03, H, H / 2, paint, self)
	for y in [0.32, 0.86]:  # cerclages
		_cylinder(R + 0.012, R + 0.012, 0.05, y, dark, self)
	head.position.y = H
	add_child(head)
	_box(HEAD, Vector3(0, HEAD.y / 2, 0), paint)
	var front := HEAD.z / 2
	_box(Vector3(MOUTH.x, MOUTH.y, 0.04), Vector3(0, HEAD.y / 2, front - 0.01), w.material(Color(0.01, 0.01, 0.012)))
	for s in [-1, 1]:  # liseré jaune autour de la bouche
		_box(Vector3(MOUTH.x + 0.08, 0.035, 0.03), Vector3(0, HEAD.y / 2 + s * (MOUTH.y / 2 + 0.02), front + 0.01), trim)
		_box(Vector3(0.035, MOUTH.y, 0.03), Vector3(s * (MOUTH.x / 2 + 0.02), HEAD.y / 2, front + 0.01), trim)
	_cylinder(0.22, HEAD.x / 2, 0.1, HEAD.y + 0.05, paint, head)  # couvercle
	_box(Vector3(0.2, 0.05, 0.05), Vector3(0, HEAD.y + 0.13, 0), dark)  # poignée
	led.albedo_color = Color(0.3, 0.9, 1.0)
	led.emission_enabled = true
	led.emission = Color(0.3, 0.9, 1.0)
	var dot := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.05
	dot.mesh = sm
	dot.material_override = led
	dot.position = Vector3(HEAD.x / 2 - 0.08, HEAD.y - 0.08, front + 0.005)
	head.add_child(dot)
	sign_label.pixel_size = 0.0022
	sign_label.font = UiKit.TEXT_FONT
	sign_label.font_size = UiKit.size(28)
	sign_label.outline_size = 0
	sign_label.modulate = Color(0.85, 0.95, 0.95)
	sign_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # déjà traduit (et mis en capitales)
	sign_label.position = Vector3(0, HEAD.y / 2 + MOUTH.y / 2 + 0.08, front + 0.02)
	head.add_child(sign_label)
	_relabel()
	var tank := CylinderShape3D.new()
	tank.radius = R
	tank.height = H
	var col := CollisionShape3D.new()
	col.shape = tank
	col.position.y = H / 2
	add_child(col)
	var box := BoxShape3D.new()
	box.size = HEAD + Vector3(0, 0.15, 0)
	var col2 := CollisionShape3D.new()
	col2.shape = box
	col2.position.y = H + box.size.y / 2
	add_child(col2)
	mouth = _area(Vector3(MOUTH.x + 0.12, MOUTH.y + 0.14, 0.32), Vector3(0, MOUTH_Y, front + 0.12))
	mouth.body_entered.connect(_on_body_entered)
	suck = _area(Vector3(MOUTH.x + 0.5, MOUTH.y + 0.6, PULL), Vector3(0, MOUTH_Y, front + PULL / 2))
	if not w.rival.is_empty():  # salle voisine : décor
		set_process(false)
		set_physics_process(false)
		return
	Settings.changed.connect(_relabel)


func _relabel() -> void:
	sign_label.text = tr("STORAGE").to_upper() if powered else tr("OUT_OF_ORDER").to_upper()


## Hors service (boss) : bouche et aspiration coupées, voyant rouge, panneau « hors service ».
func set_powered(on: bool) -> void:
	powered = on
	mouth.set_deferred("monitoring", on)  # appelé parfois au milieu d'un pas physique
	suck.set_deferred("monitoring", on)
	set_physics_process(on)
	var c := Color(0.3, 0.9, 1.0) if on else Color(1.0, 0.15, 0.1)
	led.albedo_color = c
	led.emission = c
	_relabel()


func _cylinder(top: float, bottom: float, h: float, y: float, mat: Material, parent: Node3D) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position.y = y
	parent.add_child(mi)


func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rounded_box(size)
	mi.material_override = mat
	mi.position = pos
	head.add_child(mi)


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
	var target := to_global(Vector3(0, MOUTH_Y, HEAD.z / 2))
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
	var front := HEAD.z / 2
	if p.z > front + 1.0 or absf(p.x) > HEAD.x / 2 + 0.8:
		return Vector3.INF
	var e := Vector3(clampf(p.x, -MOUTH.x / 2, MOUTH.x / 2), clampf(p.y, MOUTH_Y - MOUTH.y / 2, MOUTH_Y + MOUTH.y / 2), front + 0.2)
	if absf(e.x - p.x) < 0.01 and absf(e.y - p.y) < 0.01:
		return Vector3.INF
	return e


func _process(delta: float) -> void:
	_glow = maxf(_glow - delta, 0.0)
	led.emission_energy_multiplier = 0.8 + _glow * 12.0


func _on_body_entered(body: Node3D) -> void:
	var f := body as Fragment
	if f == null or not f.active:
		return
	f.active = false
	GameState.deposit(f.mat, f.value)
	GameState.happened.emit("store")
	world.sfx.at("whoosh", f.global_position, -14.0, 0.1)
	world.dust(f.global_position, Economy.color(f.mat))
	f.call_deferred("deactivate")
	_glow = 0.25
	head.position.y = H + 0.02
	head.create_tween().tween_property(head, "position:y", H, 0.12)
