class_name RaceShot
extends RefCounted
## Fond du mode « course à la surface » (ModeShots) : une vraie salle, bâtie par les mêmes constructeurs que celle d'un
## joueur regardé (SpectateView : décor figé, éclairée comme la nôtre, grand écran, collecteur, borne, grille), dont le
## mur de la gaine aligne DOORS portes palières aux couleurs d'hologramme au lieu de la seule porte habituelle (un pan
## posé devant le vrai mur ; micro-ondes, robinet et machine à sous ôtés ; bandeaux du plafond ôtés, leurs lampes
## restent). Vue face à ce mur, un peu de biais, depuis l'avant de la grille : la rangée de portes en bas, le plafond
## en haut.

const DOORS := 10  ## portes palières (30 ne tiennent pas dans la largeur d'une salle)
const GAP := 3.6  ## d'une porte à l'autre
const FACE := 0.3  ## épaisseur du pan des portes, devant le vrai mur
const EXIT := Color(0.04, 0.6, 0.24)  ## panneau EXIT (RoomBuilder)
const GONE := ["Microwave", "WaterTap", "SlotMachine"]  ## contre le mur de la gaine : à la place des portes


static func make(w: MineFloor) -> InfoShot:
	var root := Node3D.new()
	var r := MineFloor.ROOM_HALF
	var shot := InfoShot.scene(w, root, Vector3(3.5, 3.0, -6.0), Vector3(0.5, 4.6, -r), 50.0)
	shot.on_ready = func() -> void: Economy.within(GameState.phase, _room.bind(w, root))  # constructeurs : dans l'arbre
	return shot


## La salle, comme SpectateView._build : w prêté le temps de la construction (étage, éclairage, salle voisine).
static func _room(w: MineFloor, root: Node3D) -> void:
	var f := 2
	while Economy.is_boss(f):
		f += 1
	var n := Economy.grid_size(f)
	var r := MineFloor.ROOM_HALF
	var home := w.level
	var doors := w.outer_doors
	var rig := w.rig
	w.rig = {}
	w.level = root
	var label := GameState.prisoner_label(Net.my_name(), GameState.prisoner)
	w.rival = {"name": label, "money": GameState.money, "bag": {}, "storage": {}, "shared": 0, "lit": true, "look": {}}
	RoomBuilder.room(w, f, n, r, false, 0)
	for c in root.get_children():  # bandeaux du plafond (RoomBuilder.strips) : face aux portes, ils filaient vers le haut
		if c is MeshInstance3D and is_equal_approx(c.position.y, MineFloor.HEIGHT - 0.03):
			c.queue_free()
	var reach := Extractor.reach(f, n, r)
	var ex := Extractor.new()
	root.add_child(ex)
	ex.setup(w, reach, false)
	GridSpots.build(w, reach, r, false)
	FloorLights.build(w, n)
	RoomBuilder.stations(w, r)
	for name in GONE:
		var prop := root.get_node_or_null(name)
		if prop:
			prop.queue_free()
	_blocks(w, root, n)
	_doors(w, root, r)
	w.rival = {}
	w.rig = rig
	w.level = home
	w.outer_doors = doors


## Une couche de blocs sur toute la grille, une seconde par endroits (toujours les mêmes).
static func _blocks(w: MineFloor, root: Node3D, n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var stacks := []
	for i in n * n:
		stacks.append([[0, 0]] if rng.randf() < 0.6 else [[0, 0], [0, 0]])
	Neighbors.fill(Neighbors.grid_node(w, root), n, stacks)


## Le pan des portes, devant le mur de la gaine : DOORS ouvertures, chacune avec ses deux battants à la couleur d'un
## joueur, son bouton d'appel et son EXIT ; entre elles et au-dessus, du béton jusqu'au plafond.
static func _doors(w: MineFloor, root: Node3D, r: float) -> void:
	var hw := Elevator.LANDING_W / 2.0
	var top := MineFloor.HEIGHT
	var z := -r + FACE / 2.0
	var concrete := w.surface("wall", RoomBuilder.CONCRETE)
	var call := w.material(RoomBuilder.CALL_COLOR, true)
	var sign := w.material(EXIT, true)
	var x0 := -(DOORS - 1) * GAP / 2.0
	var edges := [-r]
	for i in DOORS:
		var x := x0 + i * GAP
		edges.append_array([x - hw, x + hw])
		w.box(root, Vector3(hw * 2.0, top - Elevator.DOOR_H, FACE), Vector3(x, (top + Elevator.DOOR_H) / 2.0, z), concrete)
		var leaf := w.surface("door", NetColors.color(i * 3))  # couleurs bien distinctes d'une porte à l'autre
		for s in [-1, 1]:
			w.box(root, Vector3(hw, Elevator.DOOR_H, 0.12), Vector3(x + s * hw / 2.0, Elevator.DOOR_H / 2.0, -r + 0.12), leaf)
		w.box(root, Vector3(0.15, 0.15, 0.06), Vector3(x + hw + 0.45, 1.45, -r + FACE + 0.03), call)
		var exit := w.box(root, Vector3(0.96, 0.36, 0.08), Vector3(x, Elevator.DOOR_H + 0.6, -r + FACE + 0.04), sign)
		exit.rotation = Vector3(0.0, -0.02, 0.03 * (1 - 2 * (i % 2)))  # chacun penche un peu, pas pareil
	edges.append(r)
	for k in range(0, edges.size(), 2):  # pans de mur entre les ouvertures
		var a: float = edges[k]
		var b: float = edges[k + 1]
		w.box(root, Vector3(b - a, Elevator.DOOR_H, FACE), Vector3((a + b) / 2.0, Elevator.DOOR_H / 2.0, z), concrete)
