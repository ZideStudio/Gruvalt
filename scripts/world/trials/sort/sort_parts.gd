class_name SortParts
extends RefCounted
## Décor du poste de tri (SortStation), bâti une fois : le tapis (bâti, bande, lattes qui avancent, rouleaux, cadre
## rayé et lampe du poste d'examen), le mini-extracteur pendu au plafond, le mini-collecteur au bout. Tout en pavés.


## Tapis : bâti, bande sombre, lattes (s.tread), rouleaux en bout, mini-extracteur à droite, cadre rayé et lampe au
## poste d'examen (au poste d'un autre : en graphismes hauts seulement).
static func belt(s: SortStation, remote: bool) -> void:
	var w := s.w
	var start := s.slot(SortStation.SLOTS - 1) - 0.4
	var stop := SortStation.INSPECT + 0.45
	var mid := (start + stop) / 2.0
	var span := stop - start
	var y := SortStation.BELT_Y
	var bw := SortStation.BELT_W
	var steel := w.surface("steel", SortStation.FRAME)
	s.box(Vector3(span, 0.05, bw), Vector3(mid, y - 0.025, 0.0), w.material(Color(0.08, 0.08, 0.09)))
	for side in [-1.0, 1.0]:
		s.box(Vector3(span + 0.1, 0.12, 0.05), Vector3(mid, y - 0.03, side * (bw / 2.0 + 0.03)), steel)
		for x in [start + 0.1, mid, stop - 0.1]:
			s.box(Vector3(0.07, y - 0.09, 0.07), Vector3(x, (y - 0.09) / 2.0, side * (bw / 2.0 - 0.02)), steel)
	for x in [start - 0.03, stop + 0.03]:  # rouleaux : pavés à pans
		s.box(Vector3(0.12, 0.12, bw + 0.02), Vector3(x, y - 0.06, 0.0), steel)
	s.add_child(s.tread)
	var slat := w.material(Color(0.2, 0.2, 0.22))
	var x := start + SortStation.SLOT
	while x < stop - 0.02:
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.box(Vector3(0.035, 0.01, bw - 0.06))
		mi.material_override = slat
		mi.position = Vector3(x - SortStation.SLOT, y + 0.005, 0.0)
		s.tread.add_child(mi)
		x += SortStation.SLOT / 2.0
	feeder(s)
	var ins := SortStation.INSPECT
	for side in [-1.0, 1.0]:  # cadre rayé du poste
		s.box(Vector3(SortStation.SLOT, 0.03, 0.06), Vector3(ins, y + 0.04, side * (bw / 2.0 + 0.03)), w.surface("hazard", Color(1, 1, 1)))
	s.box(Vector3(0.06, 0.9, 0.06), Vector3(ins - 0.3, y + 0.45, 0.32), steel)  # lampe du poste
	s.box(Vector3(0.36, 0.06, 0.2), Vector3(ins - 0.15, y + 0.9, 0.2), steel)
	var bulb := MeshInstance3D.new()
	bulb.mesh = Shapes.box(Vector3(0.18, 0.03, 0.1))
	bulb.material_override = w.material(SortStation.BULB, true)
	bulb.position = Vector3(ins - 0.05, y + 0.86, 0.15)
	s.add_child(bulb)
	s.bulb = bulb
	var lamp := OmniLight3D.new()
	s.lamp = lamp
	lamp.light_color = SortStation.LAMP
	lamp.light_energy = 1.4
	lamp.omni_range = 1.6
	lamp.light_cull_mask = MineFloor.ROOM_LIGHTS
	lamp.position = Vector3(ins, y + 0.7, 0.0)
	s.add_child(lamp)
	if remote:
		w.look.detail(lamp, 2)


## Mini-extracteur au-dessus de la dernière place, pendu au plafond par une conduite carrée à colliers : caisson de
## fer, bandeau rayé, vide noir d'où tombent les pépites, trappes toujours grandes ouvertes (Extractor.SWING).
static func feeder(s: SortStation) -> void:
	var w := s.w
	var feed := SortStation.FEED
	var feed_h := SortStation.FEED_H
	var f := Node3D.new()
	f.position = Vector3(s.slot(SortStation.SLOTS - 1), SortStation.BELT_Y + SortStation.FEED_Y, 0.0)
	s.add_child(f)
	var iron := w.surface("iron", Color(0.22, 0.22, 0.24))
	var steel := w.surface("steel", SortStation.FRAME)
	var hazard := w.surface("hazard", Color(1, 1, 1))
	var side := feed * 2.0
	for k in [-1.0, 1.0]:
		s.box(Vector3(0.04, feed_h, side + 0.08), Vector3(k * (feed + 0.02), feed_h / 2.0, 0.0), iron, f)
		s.box(Vector3(side, feed_h, 0.04), Vector3(0.0, feed_h / 2.0, k * (feed + 0.02)), iron, f)
		s.box(Vector3(0.012, 0.1, side + 0.1), Vector3(k * (feed + 0.046), 0.05, 0.0), hazard, f)
		s.box(Vector3(side + 0.1, 0.1, 0.012), Vector3(0.0, 0.05, k * (feed + 0.046)), hazard, f)
		var hinge := Node3D.new()
		hinge.position.x = k * feed
		hinge.rotation.z = k * Extractor.SWING
		f.add_child(hinge)
		s.box(Vector3(feed, 0.03, side - 0.02), Vector3(-k * feed / 2.0, -0.015, 0.0), w.surface("plate", Color(0.3, 0.3, 0.32)), hinge)
	s.box(Vector3(side - 0.01, feed_h - 0.06, side - 0.01), Vector3(0.0, feed_h / 2.0 + 0.03, 0.0), w.material(Color.BLACK, false, true), f)
	s.box(Vector3(side + 0.1, 0.05, side + 0.1), Vector3(0.0, feed_h + 0.025, 0.0), steel, f)
	var base := feed_h + 0.05
	var span := MineFloor.HEIGHT - w.level.to_local(f.global_position).y - base
	var pipe := SortStation.PIPE
	s.box(Vector3(pipe, span, pipe), Vector3(0.0, base + span / 2.0, 0.0), iron, f)
	var rings := int(span / 1.2)
	for k in range(1, rings + 1):
		s.box(Vector3(pipe + 0.06, 0.06, pipe + 0.06), Vector3(0.0, base + span * k / (rings + 1), 0.0), steel, f)
	s.box(Vector3(0.4, 0.04, 0.4), Vector3(0.0, base + span - 0.02, 0.0), steel, f)  # platine au plafond


## Mini-collecteur au bout du tapis : caisson, gueule sombre cerclée d'orange vers le tapis, conduite carrée qui monte ;
## renvoie la gueule (repère du poste), où filent les pépites gardées.
static func collector(s: SortStation) -> Vector3:
	var w := s.w
	var y := SortStation.BELT_Y
	var c := Node3D.new()
	c.position = Vector3(SortStation.INSPECT + 0.85, 0.0, 0.03)
	c.rotation.y = -0.012
	s.add_child(c)
	s.box(Vector3(0.6, 1.25, 0.75), Vector3(0.0, 0.625, 0.0), w.surface("machine", SortStation.BODY), c)
	s.box(Vector3(0.04, 0.34, 0.5), Vector3(-0.3, y + 0.12, 0.0), w.material(Color(0.03, 0.03, 0.035)), c)
	var trim := w.material(Color(1.0, 0.5, 0.08))
	for ty in [y - 0.07, y + 0.31]:
		s.box(Vector3(0.06, 0.05, 0.58), Vector3(-0.31, ty, 0.0), trim, c)
	s.box(Vector3(0.2, 2.0, 0.2), Vector3(0.05, 2.25, 0.05), w.surface("steel", SortStation.FRAME), c)
	s.box(Vector3(0.1, 0.06, 0.1), Vector3(0.12, 1.29, -0.22), w.material(Color(0.25, 1.0, 0.35), true), c)
	return c.position + Vector3(-0.25, y + 0.12, 0.0)
