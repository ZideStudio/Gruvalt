class_name CabinSkin
extends RefCounted
## Skin de l'ascenseur (Cosmetics, onglet « elevator ») : décor de la cabine sous son nœud « CabinSkin », refait sur place
## quand le skin change. Autocollants pixel-art (motifs de MuralArt en petit, aplats : la cabine bouge, la peinture du
## béton y glisserait) ; ce qui luit suit la lampe de la cabine (Elevator.decor). Noël : guirlande d'ampoules, couronne ;
## Nouvel An : serpentins, confettis ; Pâques : fanions, œufs ; Halloween : toiles, citrouille qui luit ; Néon : tubes
## pastel dans les coins et sous le plafond.

const NODE := "CabinSkin"
const PX := 0.025  # côté d'un pixel d'autocollant (m)


## Faces intérieures de la cabine : x, fond (z négatif), avant (z positif).
static func faces() -> Vector3:
	var h := Elevator.HALF
	var t := ElevatorCabin.WALL + ElevatorCabin.PANEL
	return Vector3(h.x - t, -h.z + t, h.z - ElevatorCabin.WALL)


static func apply(e: Elevator, w: MineFloor) -> void:
	e.decor = []
	var id := str(w.rival.get("look", {}).get("elevator", Cosmetics.worn("elevator")))  # joueur regardé : le sien
	if id == Cosmetics.stock("elevator"):
		return
	var root := Node3D.new()
	root.name = NODE
	e.cabin.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var f := faces()
	var stick := func(motif: String, at: Vector3, yaw: float, mirror: bool) -> void:
		Murals.put(w, root, motif, at, yaw, rng.randf_range(-0.06, 0.06) if motif != "web" else 0.0, mirror, PX,
			func(c: Color, lit: bool) -> Material: return glow(e, w, c) if lit else w.material(c))
	var back_left := Vector3(-0.98, 1.75, f.y + 0.004)
	var back_right := Vector3(1.0, 2.3, f.y + 0.004)
	var side := Vector3(-f.x + 0.004, 1.8, 0.82)  # paroi gauche, devant le miroir
	match id:
		"christmas":
			var bulbs := ChristmasRoom.BULBS.map(func(c): return glow(e, w, c, 1.2))
			Garland.hang(root, Vector2(f.x, -f.y), Elevator.HALF.y - 0.07, 0.06, 0.14, Shapes.box(Vector3(0.03, 0.045, 0.03)),
				bulbs, w.material(Color(0.08, 0.12, 0.08)), rng, 0.03, 0.06, 0.008)
			_blink(root, bulbs)
			_wreath(w, root, back_left + Vector3(0, 0, 0.02))
			stick.call("snowflake", back_right, 0.0, false)
			stick.call("cane", side, PI / 2, false)
		"newyear":
			for k in 6:  # serpentins pendus au plafond, contre les parois
				var at := Vector3([-1, 1][k % 2] * (f.x - 0.12), Elevator.HALF.y, lerpf(f.y + 0.15, f.z - 0.3, k / 5.0))
				_streamer(w, root, at, NewYearRoom.CONFETTI[k % NewYearRoom.CONFETTI.size()], rng)
			_confetti(w, root, f, rng)
			stick.call("burst_a", back_left, 0.0, false)
			stick.call("flute", back_right, 0.0, false)
			stick.call("burst_c", side, PI / 2, false)
		"easter":
			var flags := EasterRoom.PASTEL.map(func(c): return w.material(c))
			Garland.hang(root, Vector2(f.x, -f.y), Elevator.HALF.y - 0.06, 0.08, 0.13, EasterRoom.flag(0.3), flags,
				w.material(Color(0.9, 0.88, 0.82)), rng, 0.03, 0.06, 0.008)
			for k in 4:  # un œuf dans chaque coin du sol
				var at := Vector3([-1, 1][k % 2] * (f.x - 0.12), 0.06, f.y + 0.12 if k < 2 else f.z - 0.2)
				_egg(w, root, at, EasterRoom.PASTEL[k], rng)
			stick.call("bunny", back_left, 0.0, false)
			stick.call("egg_zigzag", back_right, 0.0, false)
			stick.call("chick", side, PI / 2, false)
		"halloween":
			var half := 8 * PX  # les toiles partent des coins hauts du fond
			stick.call("web", Vector3(-f.x + half, Elevator.HALF.y - half, f.y + 0.004), 0.0, false)
			stick.call("web", Vector3(f.x - half, Elevator.HALF.y - half, f.y + 0.004), 0.0, true)
			stick.call("bat", back_right, 0.0, false)
			stick.call("ghost", side, PI / 2, false)
			_pumpkin(e, w, root, Vector3(-f.x + 0.28, 0, f.y + 0.28))
		"neon":
			var cyan := glow(e, w, NeonRoom.CYAN, NeonRoom.GLOW)
			var blue := glow(e, w, NeonRoom.BLUE, NeonRoom.GLOW)
			var top := Elevator.HALF.y - 0.03
			for sx in [-1, 1]:
				for z in [f.y + 0.03, f.z - 0.03]:  # coins verticaux
					_tube(root, Vector3(sx * (f.x - 0.03), top / 2, z), Vector3(0.03, top, 0.03), cyan)
				_tube(root, Vector3(sx * (f.x - 0.03), top, (f.y + f.z) / 2), Vector3(0.03, 0.03, f.z - f.y), blue)
			for z in [f.y + 0.03, f.z - 0.03]:
				_tube(root, Vector3(0, top, z), Vector3(f.x * 2, 0.03, 0.03), blue)


## Skin de l'ascenseur changé (terminal, console, saison) : décor refait.
static func refresh(e: Elevator) -> void:
	if not is_instance_valid(e):
		return
	var old := e.cabin.get_node_or_null(NODE)
	if old:
		old.free()
	apply(e, e.world)
	CabinLight.seal(e)  # le nouveau décor, au calque de la cabine


## Matériau qui luit, à nous : éteint avec la lampe de la cabine.
static func glow(e: Elevator, w: MineFloor, c: Color, energy := 1.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = w.material(c, true).duplicate()
	m.emission_energy_multiplier *= energy
	m.emission_enabled = e.decor_lit
	e.decor.append(m)
	return m


## Chenillard : une couleur plus vive à tour de rôle.
static func _blink(root: Node3D, mats: Array) -> void:
	var beat := [0]
	var t := Timer.new()
	t.wait_time = ChristmasRoom.BLINK
	t.autostart = true
	t.timeout.connect(func() -> void:
		beat[0] += 1
		for i in mats.size():
			mats[i].emission_energy_multiplier = 2.2 if i == beat[0] % mats.size() else 0.9)
	root.add_child(t)


## Couronne de sapin : feuillage en anneau, baies rouges, nœud.
static func _wreath(w: MineFloor, root: Node3D, at: Vector3) -> void:
	var ring := Node3D.new()
	ring.position = at
	ring.rotation.z = 0.05
	root.add_child(ring)
	for k in 16:
		var a := TAU * k / 16.0
		Kiosk.mesh(ring, Vector3(0.09, 0.07, 0.04), Vector3(cos(a), sin(a), 0) * 0.16, w.material(ChristmasRoom.GREEN.lightened(0.05 * (k % 3)))).rotation.z = a
	for k in 5:
		var a := TAU * k / 5.0 + 0.4
		Kiosk.mesh(ring, Vector3.ONE * 0.03, Vector3(cos(a) * 0.17, sin(a) * 0.17, 0.03), w.material(Color(0.85, 0.1, 0.1)))
	var bow := w.material(Color(0.85, 0.12, 0.12))
	for s in [-1, 1]:
		Kiosk.mesh(ring, Vector3(0.08, 0.05, 0.03), Vector3(s * 0.045, -0.17, 0.04), bow).rotation.z = s * 0.4


## Serpentin pendu en at : petites lamelles en zigzag.
static func _streamer(w: MineFloor, root: Node3D, at: Vector3, c: Color, rng: RandomNumberGenerator) -> void:
	var mat := w.material(c)
	var n := rng.randi_range(6, 10)
	for k in n:
		var bit := Kiosk.mesh(root, Vector3(0.035, 0.07, 0.006), at + Vector3((k % 2) * 0.025 - 0.012, -0.04 - k * 0.065, 0), mat)
		bit.rotation = Vector3(0, rng.randf() * TAU, (k % 2 - 0.5) * 0.6)


## Confettis à plat sur le sol de la cabine.
static func _confetti(w: MineFloor, root: Node3D, f: Vector3, rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Shapes.box(Vector3(0.04, 0.003, 0.026))
	mm.instance_count = 90
	for i in mm.instance_count:
		var p := Vector3(rng.randf_range(-f.x + 0.05, f.x - 0.05), 0.003, rng.randf_range(f.y + 0.05, f.z - 0.05))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
		mm.set_instance_color(i, NewYearRoom.CONFETTI[i % NewYearRoom.CONFETTI.size()])
	var mat: StandardMaterial3D = w.material(Color.WHITE).duplicate()
	mat.vertex_color_use_as_albedo = true
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)


static func _egg(w: MineFloor, root: Node3D, at: Vector3, c: Color, rng: RandomNumberGenerator) -> void:
	var s := SphereMesh.new()
	s.radius = 0.06
	s.height = 0.16
	s.radial_segments = 10
	s.rings = 6
	var mi := _mesh(root, s, at, w.material(c))
	mi.rotation = Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))


## Citrouille posée au sol, ses yeux et sa bouche qui luisent.
static func _pumpkin(e: Elevator, w: MineFloor, root: Node3D, at: Vector3) -> void:
	var p := Node3D.new()
	p.position = at
	p.rotation.y = PI / 4 + 0.1  # vers le milieu de la cabine
	root.add_child(p)
	var s := SphereMesh.new()
	s.radius = 0.2
	s.height = 0.3
	s.radial_segments = 14
	s.rings = 8
	_mesh(p, s, Vector3(0, 0.15, 0), w.material(Color(1, 0.5, 0.08)))
	Kiosk.mesh(p, Vector3(0.035, 0.08, 0.035), Vector3(0.01, 0.32, 0), w.material(Color(0.25, 0.4, 0.12))).rotation.z = 0.2
	var lit := glow(e, w, Color(1, 0.75, 0.2), 1.5)
	for sx in [-1, 1]:
		Kiosk.mesh(p, Vector3(0.05, 0.04, 0.01), Vector3(sx * 0.07, 0.2, 0.2), lit)
	Kiosk.mesh(p, Vector3(0.14, 0.03, 0.01), Vector3(0, 0.1, 0.2), lit)


static func _tube(root: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := _mesh(root, Shapes.box(size), pos, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
