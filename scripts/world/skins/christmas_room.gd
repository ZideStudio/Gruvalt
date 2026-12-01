class_name ChristmasRoom
extends RefCounted
## Salle de Noël (RoomSkin) : sapins, flocons, cadeaux et sucres d'orge peints (Murals) ; guirlande d'ampoules sous le
## plafond, qui clignote lentement par couleur ; un petit sapin décoré et ses cadeaux près du lit ; un bonnet sur les
## caméras. Le collecteur en pain d'épice : CollectorSkins.

const BULBS := [Color(1, 0.18, 0.12), Color(0.2, 1, 0.35), Color(1, 0.78, 0.25), Color(0.3, 0.5, 1)]
const BLINK := 0.9  # période du chenillard (s)
const GREEN := Color(0.1, 0.42, 0.18)


static func build(w: MineFloor, root: Node3D, r: float, rng: RandomNumberGenerator) -> void:
	Murals.paint(w, root, r, MuralArt.SETS.christmas, rng)
	var mats := BULBS.map(func(c): return RoomSkin.glow(w, c, 1.4))
	Garland.hang(root, Vector2(r, r), MineFloor.HEIGHT - 0.7, 0.55, 0.6, Shapes.rounded_box(Vector3(0.09, 0.15, 0.09)), mats,
		w.material(Color(0.08, 0.12, 0.08)), rng)
	var beat := [0]
	var t := Timer.new()
	t.wait_time = BLINK
	t.autostart = true
	t.timeout.connect(func() -> void:  # une couleur plus vive à tour de rôle
		beat[0] += 1
		for i in mats.size():
			mats[i].emission_energy_multiplier = 2.6 if i == beat[0] % mats.size() else 1.0)
	root.add_child(t)
	_tree(w, root, Vector3(r - 3.6, 0, r - 1.4), rng)
	for c in w.cams.room_cams():
		c.wear(_hat(w))


## Petit sapin : trois cônes, boules, étoile qui luit ; cadeaux au pied (graphismes hauts).
static func _tree(w: MineFloor, root: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var tree := Node3D.new()
	tree.position = at
	tree.rotation = Vector3(0.03, rng.randf() * TAU, -0.02)
	root.add_child(tree)
	Kiosk.mesh(tree, Vector3(0.18, 0.35, 0.18), Vector3(0, 0.17, 0), w.material(Color(0.35, 0.22, 0.1)))
	for k in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.95 - k * 0.22
		cone.height = 1.0 - k * 0.1
		cone.radial_segments = 10
		var y := 0.3 + k * 0.62 + cone.height / 2
		_mesh(tree, cone, Vector3(0, y, 0), w.material(GREEN.lightened(k * 0.04)))
		for b in 5:  # boules sur la pente du cône
			var a := TAU * b / 5.0 + k
			var h := rng.randf_range(0.15, 0.4)
			var rad := cone.bottom_radius * (1.0 - h / cone.height) + 0.03
			var ball := SphereMesh.new()
			ball.radius = 0.055
			ball.height = 0.11
			_mesh(tree, ball, Vector3(cos(a) * rad, y - cone.height / 2 + h, sin(a) * rad), w.material(BULBS[(b + k) % 4]))
	var star := SphereMesh.new()
	star.radius = 0.09
	star.height = 0.18
	_mesh(tree, star, Vector3(0, 2.45, 0), RoomSkin.glow(w, Color(1, 0.82, 0.3), 1.6))
	var gifts := Node3D.new()
	tree.add_child(gifts)
	w.look.detail(gifts, 2)
	for k in 3:
		var s := Vector3(rng.randf_range(0.3, 0.5), rng.randf_range(0.22, 0.4), rng.randf_range(0.3, 0.45))
		var g := Node3D.new()
		g.position = Vector3(cos(k * 2.1) * 1.05, s.y / 2, sin(k * 2.1) * 1.05)
		g.rotation.y = rng.randf() * TAU
		gifts.add_child(g)
		Kiosk.mesh(g, s, Vector3.ZERO, w.material(BULBS[k % 4].darkened(0.15)))
		var ribbon := w.material(Color(1, 0.85, 0.4) if k != 2 else Color(0.95, 0.95, 0.95))
		Kiosk.mesh(g, Vector3(s.x + 0.01, s.y + 0.01, 0.05), Vector3.ZERO, ribbon)
		Kiosk.mesh(g, Vector3(0.05, s.y + 0.01, s.z + 0.01), Vector3.ZERO, ribbon)


## Bonnet de Noël : cône rouge penché, bord et pompon blancs.
static func _hat(w: MineFloor) -> Node3D:
	var hat := Node3D.new()
	hat.position = Vector3(0, 0.02, -0.08)
	hat.rotation.z = 0.25
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.085
	cone.height = 0.2
	cone.radial_segments = 12
	_mesh(hat, cone, Vector3(0, 0.12, 0), w.material(Color(0.85, 0.1, 0.1))).rotation.z = 0.35
	var fur := CylinderMesh.new()
	fur.top_radius = 0.095
	fur.bottom_radius = 0.095
	fur.height = 0.04
	fur.radial_segments = 12
	_mesh(hat, fur, Vector3(0, 0.03, 0), w.material(Color(0.96, 0.96, 0.95)))
	var pom := SphereMesh.new()
	pom.radius = 0.028
	pom.height = 0.056
	_mesh(hat, pom, Vector3(-0.08, 0.21, 0), w.material(Color(0.96, 0.96, 0.95)))
	return hat


static func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
