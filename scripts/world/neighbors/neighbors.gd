class_name Neighbors
extends Node3D
## Salles voisines, à gauche et à droite de la nôtre, devinées à travers les vitres embuées du mur commun. En groupe
## (multijoueur), chaque côté appartient au voisin de l'anneau (Net.left, Net.right) : sa salle à notre numéro d'étage,
## à sa vraie taille (réglages de sa phase), allumée seulement quand il y est (même numéro d'étage, quelle que soit la
## phase). Alors sa silhouette (RemoteAvatar) s'y découpe devant un contre-jour, son grand écran montre « Prisonnier
## <pseudo> (n°) », son argent, son sac et son stockage, et sa grille suit la sienne. Absent : lampes et écran éteints
## (le panneau EXIT, à part, reste allumé). Sans voisin (solo, ou à deux : un seul côté), le faux joueur d'autrefois
## (Rivals), éclairé. Construites par les mêmes constructeurs, en simple décor (MineFloor.rival) : rien n'y tourne.
## Un côté se reconstruit quand son occupant ou sa phase change (rare : arrivée, départ, chute de phase).

const CHECK := 0.25  ## s entre deux relevés de présence
const BACKLIGHT := 1.2  ## contre-jour de la salle d'un voisin présent : sa silhouette se lit à travers la buée
const WALL := Color(0.32, 0.31, 0.3)

var w: MineFloor
var f := 0
var r := 0.0
var _sides := [{}, {}]  ## gauche, droite : id, phase, salle, grand écran, lampes, silhouette, grille…
var _check := 0.0
var _pose := Pose.new()


static func build(world: MineFloor, _n: int, half: float) -> void:
	var nb := Neighbors.new()
	nb.w = world
	nb.f = world.level_floor
	nb.r = half
	world.level.add_child(nb)
	for k in 2:
		nb._build_side(k)


func _ready() -> void:
	Net.received.connect(_on_message)
	Net.member_info_changed.connect(_on_info)
	Settings.changed.connect(_relight)  # le niveau de graphismes rallume des lampes : on refait l'état


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or get_parent() != w.level:  # étage quitté (pendant un trajet) : il va disparaître
		return
	_check = CHECK
	for k in 2:
		var s: Dictionary = _sides[k]
		var id := _occupant(k)
		if id != s.id or (id != 0 and int(Net.info(id).get("p", s.phase)) != s.phase):
			_build_side(k)
		_apply(k)


func _occupant(k: int) -> int:
	return Net.left if k == 0 else Net.right


func _build_side(k: int) -> void:
	var old: Dictionary = _sides[k]
	if old.has("room") and is_instance_valid(old.room):
		old.room.queue_free()
	var id := _occupant(k)
	var s := {"id": id, "phase": int(Net.info(id).get("p", GameState.phase)) if id else GameState.phase}
	_sides[k] = s
	Economy.within(s.phase, _construct.bind(k, s))


## La salle d'un côté, construite avec les réglages de la phase de son occupant (Economy.within).
func _construct(k: int, s: Dictionary) -> void:
	var side: int = [-1, 1][k]
	var home := w.level
	var doors := w.outer_doors
	var n := Economy.grid_size(f)
	var half := MineFloor.ROOM_HALF
	var boss := Economy.is_boss(f)
	var room := Node3D.new()
	room.position = Vector3(side * (r + half + 0.5), 0, 0)
	add_child(room)
	w.level = room
	var who: Dictionary = _rival_of(s.id) if s.id else GameState.rivals[k]
	w.rival = who.merged({"shared": -side})
	s.rival = w.rival  # le grand écran garde ce dictionnaire : ses mises à jour s'y voient
	RoomBuilder.room(w, f, n, half, false, -side)
	var ex := Extractor.new()
	room.add_child(ex)
	ex.setup(w, Extractor.reach(f, n, half), boss)
	GridSpots.build(w, Extractor.reach(f, n, half), half, boss)
	if not boss:
		s.grid = grid_node(w, room)
		fill(s.grid, n, [] if s.id else _random_stacks(n))
	var marks := roundi(Extractor.reach(f, n, half) * 2) if boss else n
	FloorLights.build(w, marks)
	Carpet.build(w, f, marks, half)
	RoomBuilder.stations(w, half)
	if half < r - 0.01:  # salle plus petite : un pan plein derrière nos fenêtres, au-delà de ses coins
		var length := r - half + 0.5
		for z in [-1, 1]:
			w.box(room, Vector3(0.5, MineFloor.HEIGHT, length), Vector3(-side * (half - 0.25), MineFloor.HEIGHT / 2,
				z * (half + length / 2)), w.surface("wall", WALL))
	w.rival = {}
	w.level = home
	w.outer_doors = doors  # le constructeur de salle les remplace : ce sont celles de l'ascenseur
	s.room = room
	s.board = null
	for c in room.find_children("*", "Node3D", true, false):
		if c is Board:
			s.board = c
	if s.id:
		var back := OmniLight3D.new()  # contre-jour, près de son mur du fond
		back.position = Vector3(side * (half - 2.0), 3.0, 0)
		back.omni_range = half * 1.4
		back.light_energy = BACKLIGHT
		back.light_volumetric_fog_energy = 0.0
		back.light_cull_mask = MineFloor.ROOM_LIGHTS
		room.add_child(back)
		s.avatar = RemoteAvatar.new()
		room.add_child(s.avatar)
	s.lights = room.find_children("*", "Light3D", true, false)
	_apply(k)


## Voisin présent : lampes, écran et silhouette ; absent : tout éteint. Le faux voisin reste éclairé.
func _apply(k: int) -> void:
	var s: Dictionary = _sides[k]
	if not s.get("id") or not s.has("room"):
		return
	var on := Net.present(s.id)
	if s.get("on") == on:
		return
	s.on = on
	for l in s.lights:
		if is_instance_valid(l):
			l.visible = on
	if is_instance_valid(s.board):
		s.board.screen.visible = on
	s.avatar.present = on


func _relight() -> void:
	for s in _sides:
		s.erase("on")


func _rival_of(id: int) -> Dictionary:
	var label := GameState.prisoner_label(Net.name_of(id), int(Net.info(id).get("n", 0)))
	return {"name": label, "money": 0.0, "bag": {}, "storage": {}}


func _on_info(id: int) -> void:
	for s in _sides:
		if s.get("id") == id and s.has("rival"):
			s.rival.name = _rival_of(id).name  # pseudo arrivé ou changé
			_repaint(s)


func _on_message(id: int, kind: int, bytes: PackedByteArray) -> void:
	for s in _sides:
		if s.get("id") != id or not s.has("room"):
			continue
		if kind == Wire.POSE and Wire.read_pose(bytes, _pose):
			if _pose.trial == 0:  # en épreuve commune : pour ses seuls participants (Holograms)
				s.avatar.push(_pose)
		elif kind == Wire.STATUS:
			var st := Wire.read_status(bytes)
			if not st.is_empty():
				s.rival.money = st.money
				s.rival.bag = st.bag
				s.rival.storage = st.storage
				_repaint(s)
		elif kind == Wire.GRID and s.get("grid"):
			var g := Wire.read_grid(bytes)
			if not g.is_empty():
				s.n = g.n
				s.stacks = g.cells
				fill(s.grid, g.n, g.cells)
		elif kind == Wire.GRID_CELL and s.has("stacks"):
			var c := Wire.read_cell(bytes)
			if not c.is_empty() and c.index < s.stacks.size():
				s.stacks[c.index] = c.stack
				fill(s.grid, s.n, s.stacks)


func _repaint(s: Dictionary) -> void:
	if is_instance_valid(s.get("board")):
		s.board._show("status")
		s.board.screen.bake()


static func grid_node(w: MineFloor, room: Node3D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = w.cube(MineFloor.CELL)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = w.surface("rock", MineFloor.GREY, true)
	room.add_child(mmi)
	return mmi


## Grille en une seule MultiMesh : stacks, une pile par case ([indice de matériau, usure], de bas en haut).
static func fill(mmi: MultiMeshInstance3D, n: int, stacks: Array) -> void:
	var mats := Wire.materials()
	var at := []
	for i in mini(stacks.size(), n * n):
		var cell := Vector3(i % n - (n - 1) / 2.0, 0.5, floorf(float(i) / n) - (n - 1) / 2.0) * MineFloor.CELL
		for h in stacks[i].size():
			at.append([cell + Vector3.UP * MineFloor.CELL * h, mats[stacks[i][h][0]]])
	var mm := mmi.multimesh
	mm.instance_count = at.size()
	for j in at.size():
		mm.set_instance_transform(j, Transform3D(Basis(), at[j][0]))
		var shade := ArtStyle.rock_shade(at[j][1])  # roche plus sombre si minerai rare
		mm.set_instance_color(j, Color(shade, shade, shade))


## Grille d'un faux voisin : des blocs (pas tous, couches du dessus comprises), au hasard.
func _random_stacks(n: int) -> Array:
	var hs := Economy.heights(f)
	var mats := Wire.materials()
	var out := []
	for i in n * n:
		var stack := []
		for h in mini(int(hs[i]), Wire.MAX_STACK):
			if h > 0 and w.rng.randf() >= 0.75:
				break
			stack.append([maxi(mats.find(Economy.roll_material(f, w.rng)), 0), 0])
		out.append(stack)
	return out
