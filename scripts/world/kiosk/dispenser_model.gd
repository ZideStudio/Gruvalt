class_name DispenserModel
extends RefCounted
## Construction de la zone de livraison (Dispenser) : goulotte, trappe, gyrophare, poussière.


static func build(d: Dispenser, w: MineFloor) -> void:
	d.add_child(d.hood)
	_hood(d, w)
	_flap(d, w)
	_beacon(d, w)
	_puff(d, w)


## Goulotte en saillie : chapeau, joues, bec incliné ; bandes de danger sur sa face.
static func _hood(d: Dispenser, w: MineFloor) -> void:
	var metal := w.material(Kiosk.METAL)
	var top := Vector3(Dispenser.HOLE.x + 0.12, 0.05, Dispenser.HOOD)
	var top_at := Vector3(0, Dispenser.CHUTE_Y + Dispenser.HOLE.y / 2 + 0.025, Dispenser.FRONT + Dispenser.HOOD / 2)
	Kiosk.mesh(d.hood, top, top_at, metal)
	Kiosk.box(d, top, top_at)
	var cheek := Vector3(0.06, Dispenser.HOLE.y + 0.1, Dispenser.HOOD)
	for s in [-1, 1]:
		var at := Vector3(s * (Dispenser.HOLE.x / 2 + 0.03), Dispenser.CHUTE_Y, Dispenser.FRONT + Dispenser.HOOD / 2)
		Kiosk.mesh(d.hood, cheek, at, metal)
		Kiosk.box(d, cheek, at)
		_hazard(d, Vector2(cheek.x, cheek.y), Vector3(at.x, at.y, Dispenser.FRONT + Dispenser.HOOD + 0.002))
	_hazard(d, Vector2(top.x, top.y), Vector3(0, top_at.y, Dispenser.FRONT + Dispenser.HOOD + 0.002))
	var lip := Kiosk.mesh(d.hood, Vector3(Dispenser.HOLE.x + 0.12, 0.04, Dispenser.HOOD + 0.1), Vector3(0, Dispenser.CHUTE_Y - Dispenser.HOLE.y / 2 - 0.03, Dispenser.FRONT + (Dispenser.HOOD + 0.1) / 2), metal)
	lip.rotation.x = 0.18  # bec qui penche vers la salle
	Kiosk.box(d, Vector3(Dispenser.HOLE.x + 0.12, 0.04, Dispenser.HOOD + 0.1), lip.position + Vector3.DOWN * 0.02)


## Bande de danger (jaune et noir en biais) de taille size, face à la salle.
static func _hazard(d: Dispenser, size: Vector2, pos: Vector3) -> void:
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
	d.hood.add_child(mi)


## Lourde trappe orange, charnière apparente, poignée : pendue devant l'ouverture, elle se lève pour livrer.
static func _flap(d: Dispenser, w: MineFloor) -> void:
	d.hinge.position = Vector3(0, Dispenser.CHUTE_Y + Dispenser.HOLE.y / 2, Dispenser.FRONT + Dispenser.HOOD - 0.02)
	d.hood.add_child(d.hinge)
	var h := Dispenser.HOLE.y
	Kiosk.mesh(d.hinge, Vector3(Dispenser.HOLE.x - 0.01, h, 0.022), Vector3(0, -h / 2, 0), w.material(Color(0.86, 0.42, 0.1)))
	var dark := w.material(Kiosk.METAL)
	for k in 2:  # nervures
		Kiosk.mesh(d.hinge, Vector3(Dispenser.HOLE.x - 0.06, 0.018, 0.012), Vector3(0, -0.06 - k * 0.07, 0.015), dark)
	Kiosk.mesh(d.hinge, Vector3(0.14, 0.022, 0.03), Vector3(0, -h + 0.035, 0.026), w.material(Kiosk.METAL.lightened(0.35)))  # poignée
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
		d.hinge.add_child(c)


## Gyrophare au sommet : éteint au repos, il tourne au jaune et éclaire pendant une livraison.
static func _beacon(d: Dispenser, w: MineFloor) -> void:
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.065
	cm.bottom_radius = 0.075
	cm.height = 0.05
	base.mesh = cm
	base.material_override = w.material(Kiosk.METAL)
	base.position = Vector3(0.08, Kiosk.TOWER.y + 0.05, -0.05)
	d.add_child(base)
	d.dome = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.06
	sm.is_hemisphere = true
	d.dome.mesh = sm
	d.dome.position = base.position + Vector3.UP * 0.025
	d.add_child(d.dome)
	d.lamp.light_color = Dispenser.AMBER
	d.lamp.omni_range = 3.0
	d.lamp.light_volumetric_fog_energy = 0.0
	d.lamp.position = d.dome.position + Vector3(0, 0.08, 0.1)
	d.add_child(d.lamp)


## Poussière soufflée hors de la goulotte pendant une livraison.
static func _puff(d: Dispenser, w: MineFloor) -> void:
	var dm := BoxMesh.new()
	dm.size = Vector3.ONE * 0.016
	d.puff.mesh = dm
	d.puff.material_override = w.material(Color(0.62, 0.63, 0.62))
	d.puff.amount = 26
	d.puff.lifetime = 0.5
	d.puff.emitting = false
	d.puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	d.puff.emission_box_extents = Vector3(Dispenser.HOLE.x * 0.4, Dispenser.HOLE.y * 0.3, 0.02)
	d.puff.direction = Vector3(0, 0.15, 1)
	d.puff.spread = 22
	d.puff.gravity = Vector3(0, -2.0, 0)
	d.puff.initial_velocity_min = 2.0
	d.puff.initial_velocity_max = 4.0
	d.puff.damping_min = 2.5
	d.puff.damping_max = 4.0
	d.puff.scale_amount_min = 0.6
	d.puff.scale_amount_max = 1.4
	d.puff.position = Vector3(0, Dispenser.CHUTE_Y, Dispenser.FRONT + Dispenser.HOOD + 0.03)
	d.add_child(d.puff)

