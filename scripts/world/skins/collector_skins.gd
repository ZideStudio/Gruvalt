class_name CollectorSkins
extends RefCounted
## Habits du collecteur (Collector) selon le skin de la salle (RoomSkin) : teintes de la machine (carcasse en panneaux
## rivetés, cerclages, dents, bandes « danger » du linteau : CollectorModel), puis ornements aux mesures du collecteur
## avant sa mise à l'échelle (Collector._piece) : coulures de glaçage, sucres d'orge et bonbons ; œufs de Pâques ; yeux et
## gueule de citrouille qui luisent ; cadre néon.

## Carcasse, cerclages (capot, montants, cadre, conduit), dents de la gueule, bandes du linteau [surface, teinte].
const PALETTE := {
	"concrete": {"hull": Color(0.2, 0.21, 0.22), "trim": Color(0.08, 0.08, 0.09), "teeth": Color(0.5, 0.51, 0.53),
		"hazard": ["hazard", Color(0.92, 0.7, 0.08)]},
	"christmas": {"hull": Color(0.5, 0.27, 0.1), "trim": Color(0.3, 0.15, 0.06), "teeth": Color(0.97, 0.95, 0.9),
		"hazard": ["candy", Color(0.85, 0.12, 0.12)]},
	"newyear": {"hull": Color(0.06, 0.08, 0.2), "trim": Color(0.95, 0.75, 0.3), "teeth": Color(0.95, 0.75, 0.3),
		"hazard": ["hazard", Color(0.95, 0.75, 0.3)]},
	"halloween": {"hull": Color(0.82, 0.38, 0.05), "trim": Color(0.12, 0.2, 0.06), "teeth": Color(0.95, 0.9, 0.75),
		"hazard": ["hazard", Color(1, 0.62, 0.12)]},
	# Sans lueur : seul le cadre de la gueule luit (dress).
	"neon": {"hull": Color(0.13, 0.13, 0.16), "trim": Color(0.2, 0.21, 0.25), "teeth": Color(0.55, 0.57, 0.62),
		"hazard": ["hazard", Color(0.3, 0.5, 0.58)]},
}
const CANDY := [Color(0.9, 0.15, 0.15), Color(0.2, 0.8, 0.3), Color(1, 0.8, 0.2), Color(0.3, 0.5, 1), Color(0.9, 0.4, 0.8)]
const PASTEL := [Color(1, 0.65, 0.75), Color(0.6, 0.92, 0.75), Color(1, 0.9, 0.45), Color(0.72, 0.62, 1), Color(0.6, 0.8, 1)]


## Teintes du skin id (d'origine s'il n'en a pas).
static func palette(id: String) -> Dictionary:
	return PALETTE.get(id, PALETTE.concrete)


## Carcasse : panneaux rivetés en pixels, à la teinte du skin de la salle.
static func hull(w: MineFloor) -> Material:
	return w.surface("machine", palette(RoomSkin.current(w)).hull)


## Cerclages : capot, montants, cadre de la gueule, bagues du conduit.
static func iron(w: MineFloor) -> Material:
	return w.material(palette(RoomSkin.current(w)).trim)


## Teinte des dents de la gueule (acier).
static func teeth(w: MineFloor) -> Color:
	return palette(RoomSkin.current(w)).teeth


## Bandes du linteau.
static func hazard(w: MineFloor) -> Material:
	var h: Array = palette(RoomSkin.current(w)).hazard
	return w.surface(h[0], h[1])


## Ornements du skin de la salle, une fois le collecteur construit.
static func dress(c: Collector) -> void:
	var w := c.world
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var top := Collector.LIP + Collector.MOUTH.y
	var z := Collector.D + 0.05  # devant le cadre de la gueule
	match RoomSkin.current(w):
		"christmas":
			var icing := w.material(Color(0.97, 0.96, 0.93))
			c._piece(Vector3(Collector.W + 0.1, 0.06, Collector.D + 0.08), Vector3(0, Collector.H + CollectorModel.CAP + 0.03, Collector.D / 2), icing, false)
			for y in [Collector.H + 0.02, top + CollectorModel.BAR]:  # coulures sous le capot et sous le cadre de la gueule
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
				var at := Vector3(cos(a) * (Collector.MOUTH.x / 2 + 0.14), Collector.LIP + Collector.MOUTH.y / 2 + sin(a) * (Collector.MOUTH.y / 2 + 0.14), z)
				if k >= 12:
					at = Vector3(rng.randf_range(-0.7, 0.7), Collector.H + CollectorModel.CAP + 0.06, rng.randf_range(0.2, Collector.D - 0.1))
				_egg(c, at, PASTEL[k % PASTEL.size()], rng.randf_range(-0.4, 0.4))
		"halloween":
			var eye := RoomSkin.glow(w, Color(1, 0.7, 0.15), 1.4)
			for s in [-1, 1]:
				_triangle(c, Vector3(s * 0.38, top + 0.36, z), 0.32, eye, s * 0.15)
			c._piece(Vector3(Collector.MOUTH.x, Collector.MOUTH.y, 0.02), Vector3(0, Collector.LIP + Collector.MOUTH.y / 2,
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
			var e := CollectorModel.BAR / 2
			for s in [-1, 1]:  # cadre de tubes sur celui de la gueule
				c._piece(Vector3(m.x + 2 * e + 0.035, 0.035, 0.035), Vector3(0, Collector.LIP + m.y / 2 + s * (m.y / 2 + e), z), tube, false)
				c._piece(Vector3(0.035, m.y + 2 * e, 0.035), Vector3(s * (m.x / 2 + e), Collector.LIP + m.y / 2, z), tube, false)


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
