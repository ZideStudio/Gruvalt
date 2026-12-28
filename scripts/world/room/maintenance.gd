class_name Maintenance
extends RefCounted
## Étage de maintenance au-dessus du plafond d'un étage (visible depuis la cabine, très peu éclairé) : un
## tapis roulant par rangée de la grille arrive de la droite depuis un tunnel sans fin, file de blocs retenue par une
## barrière. Au-dessus d'un boss, l'étage de maintenance est BOSS_SCALE fois plus haut (Shaft.roof) et un seul tapis,
## BOSS_SCALE fois plus large et vide, a livré le boss : la salle paraît vide. Phases 1 et 2 ; en phase 3, la vraie
## salle : ControlRoom.

const BOSS_SCALE := 2.0


## Demi-largeur de la bande des tapis et hauteur libre du tunnel (la fente du mur droit suit).
static func belt(f: int, n: int) -> Vector2:
	var k := BOSS_SCALE if Economy.is_boss(f) else 1.0
	return Vector2(n * MineFloor.CELL / 2.0 * k, 1.5 * k)


static func build(w: MineFloor, f: int, n: int, r: float) -> void:
	if ControlRoom.on():
		ControlRoom.build(w, w.level, f)
		return
	var boss := Economy.is_boss(f)
	var k := BOSS_SCALE if boss else 1.0
	var band := belt(f, n)
	var floor_y := MineFloor.HEIGHT + 0.5
	var half := band.x
	var gap := half + 0.3
	var reach := Extractor.reach(f, n, r) - 0.25  # bord de la trappe du plafond, au-dessus de l'extracteur
	var x_end := reach + 0.25
	var x_far := r + 0.5 + MineFloor.TUNNEL
	var concrete := w.surface("wall", Color(0.3, 0.29, 0.28), false, true)
	var yellow := w.material(Color(0.9, 0.7, 0.1), false, true)
	RoomBuilder.dark(w, Vector3(reach * 2, 0.04, reach * 2), Vector3(0, floor_y + 0.02, 0), w.material(Color(0.2, 0.2, 0.22), false, true))
	var mid := r + 0.5 + MineFloor.TUNNEL / 2
	# Sol du tunnel mince : il passe au-dessus du plafond de la salle voisine sans face confondue.
	RoomBuilder.dark(w, Vector3(MineFloor.TUNNEL, 0.2, gap * 2 + 1), Vector3(mid, floor_y - 0.1, 0), w.surface("floor", Color(0.3, 0.29, 0.28), false, true))
	RoomBuilder.dark(w, Vector3(MineFloor.TUNNEL, 0.5, gap * 2 + 1), Vector3(mid, floor_y + band.y + 0.25, 0), w.surface("ceiling", Color(0.3, 0.29, 0.28), false, true))
	for s in [-1, 1]:
		RoomBuilder.dark(w, Vector3(MineFloor.TUNNEL, band.y, 0.5), Vector3(mid, floor_y + band.y / 2, s * (gap + 0.25)), concrete)
	var belt_mat := w.material(Color(0.1, 0.1, 0.1), false, true)
	if boss:
		RoomBuilder.dark(w, Vector3(x_far - x_end, 0.3 * 2, half * 2 - 0.1), Vector3((x_end + x_far) / 2, floor_y + 0.3, 0), belt_mat)
	else:
		_queue(w, n, floor_y, x_end, x_far, belt_mat)
	var bar := 0.12 * (1.5 if boss else 1.0)
	RoomBuilder.dark(w, Vector3(bar, bar, half * 2 + 0.2), Vector3(x_end + 0.05, floor_y + 1.1 * k, 0), yellow)
	for s in [-1, 1]:
		RoomBuilder.dark(w, Vector3(bar * 0.8, 1.1 * k, bar * 0.8), Vector3(x_end + 0.05, floor_y + 0.55 * k, s * (half + 0.1)), yellow)
	_lamp(w, Vector3(1.5, floor_y + (8.0 if boss else 4.2), -r + 1.5), 15.0 if boss else 9.5, 0.5 if boss else 0.36)
	if boss:  # au bout du tapis géant, qu'on devine depuis la cabine
		_lamp(w, Vector3(x_end + 2.0, floor_y + band.y - 0.5, 0), 9.0, 0.45)


## Un tapis par rangée de la grille, et sa file de blocs (un seul MultiMesh, coloré par instance).
static func _queue(w: MineFloor, n: int, floor_y: float, x_end: float, x_far: float, belt_mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = w.cube(0.85)
	mm.instance_count = n * MineFloor.QUEUE
	for z in n:
		var cz := (z - (n - 1) / 2.0) * MineFloor.CELL
		RoomBuilder.dark(w, Vector3(x_far - x_end, 0.3, 0.9), Vector3((x_end + x_far) / 2, floor_y + 0.15, cz), belt_mat)
		for q in MineFloor.QUEUE:
			mm.set_instance_transform(z * MineFloor.QUEUE + q, Transform3D(Basis(), Vector3(x_end + 0.55 + q * 1.1, floor_y + 0.725, cz)))
			var f := ArtStyle.rock_shade(Economy.roll_material(w.level_floor, w.rng))  # roche plus sombre si minerai rare
			mm.set_instance_color(z * MineFloor.QUEUE + q, Color(f, f, f))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.layers = MineFloor.DARK
	mmi.material_override = w.surface("rock", MineFloor.GREY, true, true)
	w.level.add_child(mmi)


## Lampe orange en panne (elle grésille avec les autres, voir MineFloor) : ni la salle sous le plafond, ni la cabine.
static func _lamp(w: MineFloor, pos: Vector3, reach: float, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.omni_range = reach
	lamp.light_energy = energy
	lamp.set_meta("base", energy)
	lamp.light_color = Color(1, 0.45, 0.1)
	lamp.light_cull_mask = MineFloor.DARK
	w.level.add_child(lamp)
	w.lamps.append(lamp)
