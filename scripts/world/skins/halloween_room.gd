class_name HalloweenRoom
extends RefCounted
## Salle d'Halloween (RoomSkin) : citrouilles, chauves-souris et fantômes peints (Murals) ; toiles d'araignée dans les
## coins hauts des murs latéraux ; bougies qui vacillent sur la borne (graphismes hauts). Collecteur en citrouille :
## CollectorSkins ; terminal vert sur noir : SkinPalettes.

const FLICKER := 0.09  # pas du vacillement (s)


static func build(w: MineFloor, root: Node3D, r: float, rng: RandomNumberGenerator) -> void:
	Murals.paint(w, root, r, MuralArt.SETS.halloween, rng)
	var half := MuralArt.MOTIFS.web[1].size() * Murals.PX / 2  # la toile part du coin, contre le plafond
	var y := MineFloor.HEIGHT - half
	for side in [-1, 1]:
		var yaw: float = -side * PI / 2
		for end in [-1, 1]:
			# Mur x = -r : la gauche du motif est vers +z ; x = +r : vers -z. Miroir pour l'autre coin.
			var mirror: bool = (end == -1) if side == -1 else (end == 1)
			Murals.put(w, root, "web", Vector3(side * r, y, end * (r - half)), yaw, 0.0, mirror)
	_candles(w, root, r, rng)


## Trois bougies sur le dessus de la machine du terminal, une petite lampe orange qui vacille avec leurs flammes.
static func _candles(w: MineFloor, root: Node3D, r: float, rng: RandomNumberGenerator) -> void:
	var group := Node3D.new()
	group.position = Vector3(r - Kiosk.D / 2 - 0.07, Kiosk.CENTER.y, 0.05)
	root.add_child(group)
	w.look.detail(group, 2)
	var flame := RoomSkin.glow(w, Color(1, 0.62, 0.15), 1.6)
	for z in [-0.78, -0.6, 0.72]:
		var h := rng.randf_range(0.1, 0.24)
		var wax := CylinderMesh.new()
		wax.top_radius = 0.035
		wax.bottom_radius = 0.035
		wax.height = h
		wax.radial_segments = 10
		var c := MeshInstance3D.new()
		c.mesh = wax
		c.material_override = w.material(Color(0.92, 0.88, 0.78))
		c.position = Vector3(rng.randf_range(-0.12, 0.12), h / 2, z)
		group.add_child(c)
		var f := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.018
		s.height = 0.06
		f.mesh = s
		f.material_override = flame
		f.position = c.position + Vector3(0, h / 2 + 0.035, 0)
		group.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.55, 0.2)
	l.omni_range = 2.2
	l.position = Vector3(-0.3, 0.35, 0)
	group.add_child(RoomSkin.lamp(w, l))
	var t := Timer.new()
	t.wait_time = FLICKER
	t.autostart = true
	t.timeout.connect(func() -> void:
		l.light_energy = randf_range(0.45, 0.8)
		flame.emission_energy_multiplier = randf_range(1.2, 2.0))
	group.add_child(t)
