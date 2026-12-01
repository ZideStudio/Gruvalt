class_name NewYearRoom
extends RefCounted
## Salle du Nouvel An (RoomSkin) : feux d'artifice et flûtes peints (Murals), leurs étincelles qui scintillent ;
## l'année qui commence peinte en or au-dessus de la borne ; confettis au sol, le long des murs (graphismes hauts).
## Terminal, borne et collecteur en tenue de fête : SkinPalettes, CollectorSkins.

const TWINKLE := 0.12  # pas du scintillement (s)
const CONFETTI := [Color(1, 0.8, 0.3), Color(1, 0.3, 0.75), Color(0.35, 0.85, 1), Color(0.75, 0.4, 1), Color(1, 1, 1)]


static func build(w: MineFloor, root: Node3D, r: float, rng: RandomNumberGenerator) -> void:
	Murals.paint(w, root, r, MuralArt.SETS.newyear, rng)
	var sparks := []
	for mi in root.get_children():
		if mi is MeshInstance3D:
			for i in mi.get_surface_override_material_count():
				var m = mi.get_surface_override_material(i)
				if m is StandardMaterial3D:
					sparks.append(m)
	if not sparks.is_empty():
		var t := Timer.new()
		t.wait_time = TWINKLE
		t.autostart = true
		t.timeout.connect(func() -> void:
			for k in 3:
				var m: StandardMaterial3D = sparks[randi() % sparks.size()]
				m.emission_energy_multiplier = randf_range(0.3, 3.0))
		root.add_child(t)
	_year(w, root, r)
	_confetti(w, root, r, rng)


## L'année qui commence (celle de janvier ; forcée par la console à l'automne : la suivante), en or, sur le mur de la
## borne, au-dessus d'elle.
static func _year(w: MineFloor, root: Node3D, r: float) -> void:
	var d := Time.get_date_dict_from_system()
	var tm := TextMesh.new()
	tm.font = UiKit.TEXT_FONT
	tm.font_size = 120
	tm.pixel_size = 0.02
	tm.depth = 0.0
	tm.text = str(d.year + (1 if d.month > 6 else 0))
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.material_override = w.surface("paint", Murals.tone(Color(1, 0.8, 0.3)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation = Vector3(0, -PI / 2, 0.03)
	mi.position = Vector3(r - Murals.LIFT, 5.6, 0.05)
	root.add_child(mi)


## Confettis à plat sur le sol, dans la marge entre la grille et les murs.
static func _confetti(w: MineFloor, root: Node3D, r: float, rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Shapes.rounded_box(Vector3(0.07, 0.004, 0.045))
	mm.instance_count = 500
	var inner := r * 0.5
	for i in mm.instance_count:
		var p := Vector2(rng.randf_range(-r + 0.3, r - 0.3), rng.randf_range(-r + 0.3, r - 0.3))
		if absf(p.x) < inner and absf(p.y) < inner:  # pas sur la grille ni sur le chemin des Roombots
			p = p.normalized() * rng.randf_range(inner, r - 0.3) if p.length() > 0.01 else Vector2(inner, 0)
			p = p.clamp(Vector2.ONE * (-r + 0.3), Vector2.ONE * (r - 0.3))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, 0.004, p.y)))
		mm.set_instance_color(i, CONFETTI[i % CONFETTI.size()])
	var mat: StandardMaterial3D = w.material(Color.WHITE).duplicate()
	mat.vertex_color_use_as_albedo = true
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	w.look.detail(mmi, 2)
