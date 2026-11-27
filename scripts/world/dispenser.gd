class_name Dispenser
extends StaticBody3D
## Zone de livraison : colonne droite de la borne (Kiosk). Rien n'y entre : une goulotte en saillie, cernée de bandes
## de danger, fermée par une lourde trappe orange, et un gyrophare au sommet. Les pépites gagnées aux missions
## (Missions.claim) en sortent : gyrophare allumé, la trappe se lève, la goulotte les souffle une à une sur rain_time s,
## comme l'aspistolet (nées devant sa bouche, jamais dedans : elles s'y coinceraient ; vol plané jusque dans la salle),
## dans un jet de poussière, puis se referme. Origine = au sol, la goulotte s'ouvre vers +z local.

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

var world: MineFloor
var sign_label: Label3D
var _hood := Node3D.new()  # goulotte, qui tressaute à chaque salve
var _hinge := Node3D.new()  # charnière de la trappe, en haut de l'ouverture
var _dome: MeshInstance3D
var _lamp := OmniLight3D.new()
var _puff := CPUParticles3D.new()  # jet de poussière à la sortie
var _batches: Array = []  # [minerai, pépites encore à sortir]
var _rate := 0.0  # pépites par seconde
var _due := 0.0
var _wait := 0.0  # trappe en mouvement : rien ne sort
var _blink := 0.0


func setup(w: MineFloor) -> void:
	world = w
	Kiosk.shell(self, w, Kiosk.TOWER, Vector2(0, CHUTE_Y), HOLE, DEEP, false)
	Kiosk.box(self, Vector3(Kiosk.TOWER.x, Kiosk.TOWER.y, Kiosk.D), Vector3(0, Kiosk.TOWER.y / 2, 0))
	Kiosk.rivets(self, w, Vector2(0, 0.5), Vector2(Kiosk.TOWER.x - 0.12, 0.6))
	add_child(_hood)
	_build_hood(w)
	_build_flap(w)
	_build_beacon(w)
	_build_puff(w)
	sign_label = Kiosk.stencil(self, Vector3(0, CHUTE_Y + HOLE.y / 2 + 0.2, FRONT + 0.004))
	_light(false)
	set_process(false)
	if w.rival.is_empty():
		Settings.changed.connect(_relabel)
	_relabel()


## Goulotte en saillie : chapeau, joues, bec incliné ; bandes de danger sur sa face.
func _build_hood(w: MineFloor) -> void:
	var metal := w.material(Kiosk.METAL)
	var top := Vector3(HOLE.x + 0.12, 0.05, HOOD)
	var top_at := Vector3(0, CHUTE_Y + HOLE.y / 2 + 0.025, FRONT + HOOD / 2)
	Kiosk.mesh(_hood, top, top_at, metal)
	Kiosk.box(self, top, top_at)
	var cheek := Vector3(0.06, HOLE.y + 0.1, HOOD)
	for s in [-1, 1]:
		var at := Vector3(s * (HOLE.x / 2 + 0.03), CHUTE_Y, FRONT + HOOD / 2)
		Kiosk.mesh(_hood, cheek, at, metal)
		Kiosk.box(self, cheek, at)
		_hazard(Vector2(cheek.x, cheek.y), Vector3(at.x, at.y, FRONT + HOOD + 0.002))
	_hazard(Vector2(top.x, top.y), Vector3(0, top_at.y, FRONT + HOOD + 0.002))
	var lip := Kiosk.mesh(_hood, Vector3(HOLE.x + 0.12, 0.04, HOOD + 0.1), Vector3(0, CHUTE_Y - HOLE.y / 2 - 0.03, FRONT + (HOOD + 0.1) / 2), metal)
	lip.rotation.x = 0.18  # bec qui penche vers la salle
	Kiosk.box(self, Vector3(HOLE.x + 0.12, 0.04, HOOD + 0.1), lip.position + Vector3.DOWN * 0.02)


## Bande de danger (jaune et noir en biais) de taille size, face à la salle.
func _hazard(size: Vector2, pos: Vector3) -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for x in 16:
		for y in 16:
			img.set_pixel(x, y, Color(0.95, 0.72, 0.1) if (x + y) / 4 % 2 == 0 else Color(0.06, 0.06, 0.06))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = Vector3(size.x / 0.06, size.y / 0.06, 1)  # rayures de même largeur partout
	CelShading.toon(m)
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	_hood.add_child(mi)


## Lourde trappe orange, charnière apparente, poignée : pendue devant l'ouverture, elle se lève pour livrer.
func _build_flap(w: MineFloor) -> void:
	_hinge.position = Vector3(0, CHUTE_Y + HOLE.y / 2, FRONT + HOOD - 0.02)
	_hood.add_child(_hinge)
	var h := HOLE.y
	Kiosk.mesh(_hinge, Vector3(HOLE.x - 0.01, h, 0.022), Vector3(0, -h / 2, 0), w.material(Color(0.86, 0.42, 0.1)))
	var dark := w.material(Kiosk.METAL)
	for k in 2:  # nervures
		Kiosk.mesh(_hinge, Vector3(HOLE.x - 0.06, 0.018, 0.012), Vector3(0, -0.06 - k * 0.07, 0.015), dark)
	Kiosk.mesh(_hinge, Vector3(0.14, 0.022, 0.03), Vector3(0, -h + 0.035, 0.026), w.material(Kiosk.METAL.lightened(0.35)))  # poignée
	for x in [-0.13, 0.0, 0.13]:  # charnons
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.016
		cm.bottom_radius = 0.016
		cm.height = 0.07
		cm.radial_segments = 10
		c.mesh = cm
		c.material_override = dark
		c.rotation.z = PI / 2
		c.position = Vector3(x, 0, 0.004)
		_hinge.add_child(c)


## Gyrophare au sommet : éteint au repos, il tourne au jaune et éclaire pendant une livraison.
func _build_beacon(w: MineFloor) -> void:
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.065
	cm.bottom_radius = 0.075
	cm.height = 0.05
	base.mesh = cm
	base.material_override = w.material(Kiosk.METAL)
	base.position = Vector3(0.08, Kiosk.TOWER.y + 0.05, -0.05)
	add_child(base)
	_dome = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.06
	sm.is_hemisphere = true
	_dome.mesh = sm
	_dome.position = base.position + Vector3.UP * 0.025
	add_child(_dome)
	_lamp.light_color = AMBER
	_lamp.omni_range = 3.0
	_lamp.light_volumetric_fog_energy = 0.0
	_lamp.position = _dome.position + Vector3(0, 0.08, 0.1)
	add_child(_lamp)


## Poussière soufflée hors de la goulotte pendant une livraison.
func _build_puff(w: MineFloor) -> void:
	var dm := BoxMesh.new()
	dm.size = Vector3.ONE * 0.016
	_puff.mesh = dm
	_puff.material_override = w.material(Color(0.62, 0.63, 0.62))
	_puff.amount = 26
	_puff.lifetime = 0.5
	_puff.emitting = false
	_puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_puff.emission_box_extents = Vector3(HOLE.x * 0.4, HOLE.y * 0.3, 0.02)
	_puff.direction = Vector3(0, 0.15, 1)
	_puff.spread = 22
	_puff.gravity = Vector3(0, -2.0, 0)
	_puff.initial_velocity_min = 2.0
	_puff.initial_velocity_max = 4.0
	_puff.damping_min = 2.5
	_puff.damping_max = 4.0
	_puff.scale_amount_min = 0.6
	_puff.scale_amount_max = 1.4
	_puff.position = Vector3(0, CHUTE_Y, FRONT + HOOD + 0.03)
	add_child(_puff)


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
	if is_processing():
		return
	_wait = OPEN
	_due = 0.0
	_light(true)
	world.sfx.at("flap_open", _hinge.global_position, -8.0, 0.05)
	_hinge.create_tween().tween_property(_hinge, "rotation:x", -1.5, OPEN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	world.dust(to_global(Vector3(0, CHUTE_Y, FRONT + HOOD + 0.05)), Kiosk.PAINT.lightened(0.4))
	set_process(true)


func _process(delta: float) -> void:
	_blink += delta
	_lamp.light_energy = 0.4 + 1.4 * absf(sin(_blink * 6.0))  # gyrophare
	_puff.emitting = _wait <= 0.0 and not _batches.is_empty()
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0 and _batches.is_empty():
			_close()
		return
	if _batches.is_empty():
		return
	_due += _rate * delta
	var shots := 0
	while _due >= 1.0 and not _batches.is_empty():
		_due -= 1.0
		var b: Array = _batches[0]
		_shoot(b[0])
		shots += 1
		b[1] -= 1
		if b[1] <= 0:
			_batches.pop_front()
	if shots > 0 and _hood.position.z <= 0.0:
		_hood.position.z = 0.012  # la goulotte tressaute à chaque salve
		_hood.create_tween().tween_property(_hood, "position:z", 0.0, 0.08)
	if _batches.is_empty():
		_rate = 0.0
		_wait = SHUT  # puis la trappe se referme (_close)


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
	_puff.emitting = false
	_light(false)
	world.sfx.at("flap_close", _hinge.global_position, -8.0, 0.05)
	_hinge.create_tween().tween_property(_hinge, "rotation:x", 0.0, OPEN).set_trans(Tween.TRANS_SINE)


func _light(busy: bool) -> void:
	_dome.material_override = world.material(AMBER, true) if busy else world.material(Color(0.5, 0.3, 0.1))
	_lamp.visible = busy
