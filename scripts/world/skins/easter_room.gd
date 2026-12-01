class_name EasterRoom
extends RefCounted
## Salle de Pâques (RoomSkin) : œufs décorés, lapin et poussin peints (Murals) ; fanions pastel sous le plafond ; un
## panier d'œufs près des toilettes (graphismes hauts). Les petits œufs du collecteur : CollectorSkins.

const PASTEL := [Color(1, 0.65, 0.75), Color(0.6, 0.92, 0.75), Color(1, 0.9, 0.45), Color(0.72, 0.62, 1), Color(0.6, 0.8, 1)]


static func build(w: MineFloor, root: Node3D, r: float, rng: RandomNumberGenerator) -> void:
	Murals.paint(w, root, r, MuralArt.SETS.easter, rng)
	var mats := PASTEL.map(func(c): return w.material(c))
	Garland.hang(root, Vector2(r, r), MineFloor.HEIGHT - 0.9, 0.7, 0.55, flag(1.0), mats, w.material(Color(0.9, 0.88, 0.82)), rng)
	_basket(w, root, Vector3(-r + 1.3, 0, r - 2.4), rng)


## Fanion : triangle pointe en bas, accroché par son bord du haut, visible des deux côtés ; k : échelle.
static func flag(k: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector3(-0.17, 0, 0) * k, Vector3(0.17, 0, 0) * k, Vector3(0, -0.42, 0) * k]
	st.set_normal(Vector3.BACK)
	for p in pts:
		st.add_vertex(p)
	st.set_normal(Vector3.FORWARD)
	for p in [pts[0], pts[2], pts[1]]:
		st.add_vertex(p + Vector3(0, 0, -0.002))
	return st.commit()


## Panier d'osier (cylindre évasé, anse en arc) et ses œufs.
static func _basket(w: MineFloor, root: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var b := Node3D.new()
	b.position = at
	b.rotation = Vector3(0.02, rng.randf() * TAU, -0.03)
	root.add_child(b)
	w.look.detail(b, 2)
	var wicker := w.material(Color(0.62, 0.45, 0.24))
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.32
	cyl.bottom_radius = 0.25
	cyl.height = 0.26
	cyl.radial_segments = 14
	var body := MeshInstance3D.new()
	body.mesh = cyl
	body.material_override = wicker
	body.position.y = 0.13
	b.add_child(body)
	for k in 7:  # anse : petits pavés sur un demi-cercle
		var a := PI * (k + 0.5) / 7.0
		var seg := Kiosk.mesh(b, Vector3(0.05, 0.1, 0.04), Vector3(cos(a) * 0.3, 0.26 + sin(a) * 0.3, 0), wicker)
		seg.rotation.z = a - PI / 2
	for k in 7:
		var egg := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.07
		s.height = 0.19
		s.radial_segments = 10
		s.rings = 6
		egg.mesh = s
		egg.material_override = w.material(PASTEL[k % PASTEL.size()])
		var a := TAU * k / 7.0
		egg.position = Vector3(cos(a) * 0.17, 0.3, sin(a) * 0.17) * (0.3 if k == 0 else 1.0)
		egg.rotation = Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
		b.add_child(egg)
