class_name CollectorSkins
extends RefCounted
## Habits du collecteur (Collector) selon le skin de la salle (RoomSkin) : briques pixel-art générées (noires d'origine,
## pain d'épice au glaçage blanc, bleu nuit aux joints d'or, citrouille, graphite aux joints cyan éteints),
## cerclages, puis ornements aux mesures du collecteur avant sa mise à l'échelle (Collector._piece) : coulures de
## glaçage, sucres d'orge et bonbons ; œufs de Pâques ; yeux et gueule de citrouille qui luisent ; cadre néon.

## Briques, joints (couleurs de base, variées pixel par pixel).
const BRICKS := {
	"concrete": [Color(0.11, 0.105, 0.1), Color(0.24, 0.22, 0.2)],
	"christmas": [Color(0.5, 0.27, 0.1), Color(0.97, 0.95, 0.9)],
	"newyear": [Color(0.06, 0.08, 0.2), Color(0.95, 0.75, 0.3)],
	"halloween": [Color(0.82, 0.38, 0.05), Color(0.28, 0.12, 0.02)],
	"neon": [Color(0.13, 0.13, 0.16), Color(0.3, 0.5, 0.58)],  # sans lueur : seul le cadre de la gueule luit
}
const CANDY := [Color(0.9, 0.15, 0.15), Color(0.2, 0.8, 0.3), Color(1, 0.8, 0.2), Color(0.3, 0.5, 1), Color(0.9, 0.4, 0.8)]
const PASTEL := [Color(1, 0.65, 0.75), Color(0.6, 0.92, 0.75), Color(1, 0.9, 0.45), Color(0.72, 0.62, 1), Color(0.6, 0.8, 1)]

static var _mats := {}


## Matériau des briques du skin de la salle (texture générée une fois par skin).
static func bricks(w: MineFloor) -> StandardMaterial3D:
	var id := RoomSkin.current(w)
	id = id if BRICKS.has(id) else "concrete"
	if not _mats.has(id):
		_mats[id] = _make(id)
	return _mats[id]


## Cerclages de la façade.
static func iron(w: MineFloor) -> Material:
	match RoomSkin.current(w):
		"newyear":
			return w.material(Color(0.95, 0.75, 0.3))
		"halloween":
			return w.material(Color(0.12, 0.2, 0.06))
		"neon":
			return RoomSkin.glow(w, Color(1, 0.55, 0.85), 0.7)
	return w.material(Color(0.12, 0.12, 0.13))


## Briques 64 × 64 (filtrage au plus proche), plaquées en triplanaire.
static func _make(id: String) -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var base: Color = BRICKS[id][0]
	var mortar: Color = BRICKS[id][1]
	for row in 8:
		var shift := 8 if row % 2 == 1 else 0
		for b in 5:
			var c := base.lightened(rng.randf() * 0.08)
			for y in 8:
				for x in 16:
					var px := (b * 16 + x - shift + 64) % 64
					var joint := y == 7 or x == 15
					img.set_pixel(px, row * 8 + y, mortar if joint else c.darkened(rng.randf() * 0.1))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 1.5
	return m


## Ornements du skin de la salle, une fois le collecteur construit.
static func dress(c: Collector) -> void:
	var w := c.world
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var top := 0.45 + Collector.MOUTH.y
	var z := Collector.D + 0.03
	match RoomSkin.current(w):
		"christmas":
			var icing := w.material(Color(0.97, 0.96, 0.93))
			c._piece(Vector3(Collector.W + 0.06, 0.08, Collector.D + 0.06), Vector3(0, Collector.H + 0.03, Collector.D / 2), icing, false)
			for y in [Collector.H - 0.02, top + 0.02]:  # coulures sous le bord du haut et sous le linteau
				var x := -Collector.W / 2 + 0.05
				while x < Collector.W / 2 - 0.05:
					var len := rng.randf_range(0.06, 0.22)
					c._piece(Vector3(0.07, len, 0.04), Vector3(x, y - len / 2, z), icing, false)
					x += rng.randf_range(0.1, 0.2)
			for s in [-1, 1]:  # sucres d'orge de part et d'autre de la gueule
				for k in 13:
					var band := w.material(Color(0.88, 0.1, 0.12) if k % 2 == 0 else Color(0.98, 0.97, 0.95))
					c._piece(Vector3(0.1, 0.1, 0.1), Vector3(s * (Collector.MOUTH.x / 2 + 0.16), 0.08 + k * 0.1, z + 0.03), band, false)
			for k in 12:  # bonbons sur la façade, hors de la gueule
				var at := Vector3(rng.randf_range(-0.82, 0.82), rng.randf_range(top + 0.1, Collector.H - 0.3), z)
				c._piece(Vector3(0.08, 0.07, 0.05), at, w.material(CANDY[k % CANDY.size()]), false)
		"easter":
			for k in 16:  # autour de la gueule, puis sur le dessus
				var a := TAU * k / 12.0
				var at := Vector3(cos(a) * (Collector.MOUTH.x / 2 + 0.14), 0.45 + Collector.MOUTH.y / 2 + sin(a) * (Collector.MOUTH.y / 2 + 0.14), z)
				if k >= 12:
					at = Vector3(rng.randf_range(-0.7, 0.7), Collector.H + 0.06, rng.randf_range(0.2, Collector.D - 0.1))
				_egg(c, at, PASTEL[k % PASTEL.size()], rng.randf_range(-0.4, 0.4))
		"halloween":
			var eye := RoomSkin.glow(w, Color(1, 0.7, 0.15), 1.4)
			for s in [-1, 1]:
				_triangle(c, Vector3(s * 0.38, top + 0.36, z), 0.32, eye, s * 0.15)
			c._piece(Vector3(Collector.MOUTH.x, Collector.MOUTH.y, 0.02), Vector3(0, 0.45 + Collector.MOUTH.y / 2,
				Collector.D - Collector.RECESS + 0.03), RoomSkin.glow(w, Color(1, 0.45, 0.05), 0.8), false)
			var l := OmniLight3D.new()
			l.light_color = Color(1, 0.5, 0.1)
			l.light_energy = 0.9
			l.omni_range = 3.0 * c._k
			l.position = Vector3(0, 0.8, Collector.D + 0.4) * c._k
			c.add_child(RoomSkin.lamp(w, l))
		"neon":
			var tube := RoomSkin.glow(w, Color(0.5, 0.92, 1), 0.7)
			var m: Vector2 = Collector.MOUTH
			for s in [-1, 1]:  # cadre de tubes autour de la gueule
				c._piece(Vector3(m.x + 0.1, 0.035, 0.035), Vector3(0, 0.45 + m.y / 2 + s * (m.y / 2 + 0.03), z), tube, false)
				c._piece(Vector3(0.035, m.y + 0.03, 0.035), Vector3(s * (m.x / 2 + 0.03), 0.45 + m.y / 2, z), tube, false)


## Petit œuf collé (sphère étirée), penché de tilt.
static func _egg(c: Collector, at: Vector3, color: Color, tilt: float) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.055 * c._k
	s.height = 0.15 * c._k
	s.radial_segments = 10
	s.rings = 6
	mi.mesh = s
	mi.material_override = c.world.material(color)
	mi.position = at * c._k
	mi.rotation.z = tilt
	c.add_child(mi)


## Triangle plat pointe en bas (œil de citrouille), large de size, sur la façade.
static func _triangle(c: Collector, at: Vector3, size: float, mat: Material, roll: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for p in [Vector2(-0.5, 0.35), Vector2(0.5, 0.35), Vector2(0, -0.45)]:
		st.add_vertex(Vector3(p.x, p.y, 0) * size)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = at * c._k
	mi.rotation.z = roll
	mi.scale = Vector3.ONE * c._k
	c.add_child(mi)
