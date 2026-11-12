class_name Neighbors
extends RefCounted
## Salles voisines, à gauche et à droite de la nôtre (la place du multijoueur à venir) : la même salle, devinée à
## travers les vitres sales du mur commun (le nôtre). Son grand écran montre un autre joueur, le même pendant
## toute la partie (GameState.rivals) : son nom, une fortune pour appâter, un sac. Construites par les mêmes
## constructeurs, en simple décor (MineFloor.rival) : rien n'y tourne, peu de lumières, grille de blocs figée.


static func build(w: MineFloor, n: int, r: float) -> void:
	var home := w.level
	var doors := w.outer_doors
	var f := w.level_floor
	var boss := Economy.is_boss(f)
	for k in 2:
		var side: int = [-1, 1][k]
		var room := Node3D.new()
		room.position = Vector3(side * (r * 2 + 0.5), 0, 0)
		home.add_child(room)
		w.level = room
		w.rival = GameState.rivals[k].merged({"shared": -side})
		RoomBuilder.room(w, f, n, r, false, -side)
		var ex := Extractor.new()
		room.add_child(ex)
		ex.setup(w, Extractor.reach(f, n, r), boss)
		GridSpots.build(w, Extractor.reach(f, n, r), r, boss)
		if not boss:
			_blocks(w, n)
		FloorLights.build(w, roundi(Extractor.reach(f, n, r) * 2) if boss else n, r)
		RoomBuilder.stations(w, r)
	w.rival = {}
	w.level = home
	w.outer_doors = doors  # le constructeur de salle les remplace : ce sont celles de l'ascenseur


## Grille figée sous l'extracteur : des blocs (pas tous, couche du dessus comprise), en une seule MultiMesh.
static func _blocks(w: MineFloor, n: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = w.cube(MineFloor.CELL)
	var at: Array[Transform3D] = []
	var top := Economy.top_cells(w.level_floor)
	var high := Economy.high_cells(w.level_floor)
	for i in n * n:
		if w.rng.randf() < 0.75:
			var cell := Vector3(i % n - (n - 1) / 2.0, 0.5, floorf(float(i) / n) - (n - 1) / 2.0) * MineFloor.CELL
			at.append(Transform3D(Basis(), cell))
			if i in top and w.rng.randf() < 0.75:
				at.append(Transform3D(Basis(), cell + Vector3.UP * MineFloor.CELL))
				if i in high and w.rng.randf() < 0.75:
					at.append(Transform3D(Basis(), cell + Vector3.UP * MineFloor.CELL * 2.0))
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		var f := ArtStyle.rock_shade(Economy.roll_material(w.level_floor, w.rng))  # roche plus sombre si minerai rare
		mm.set_instance_color(i, Color(f, f, f))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = w.surface("rock", MineFloor.GREY, true)
	w.level.add_child(mmi)
