class_name SpectateView
extends Node
## Vue d'un autre joueur sur notre grand écran (multijoueur) : sa salle reconstruite dans un monde à part (SubViewport,
## comme le cratère vert de Surface), par les mêmes constructeurs en simple décor, à sa taille et aux réglages de sa
## phase, éclairée comme la vraie (lit), avec son ascenseur (SpectateLift : cabine, portes, écrans, gaine en trajet) ;
## sa grille et ses pépites (MultiMesh) suivent les siennes, la caméra sa pose (dans la cabine : sa position dans la
## cabine), l'outil qu'il tient à la même place qu'en vue joueur. Épreuves : la vue continue. Boss, le 0 : brouillé chez
## lui, il n'envoie plus rien ; on ne bâtit jamais la surface. Rendue une image sur deux, et seulement face au grand
## écran ; sans bloom (la petite image repasse par le gain de l'écran et le bloom de la vue principale).

signal changed  ## état de sa vue ou son argent : la page du grand écran se refait

const EASE := 14.0

var w: MineFloor
var _board: Board
var id := 0
var view := {}  ## dernier état reçu (Wire.VIEW) : state, floor, target, scramble
var money := -1.0  ## dernier argent reçu (Wire.STATUS), -1 : inconnu
var vp := SubViewport.new()
var _cam := Camera3D.new()
var _root := Node3D.new()
var _room: Node3D
var _key := ""  ## étage, phase et côté de la salle construite
var _grid: MultiMeshInstance3D
var _stacks := []
var _n := 1
var _frags: MultiMeshInstance3D
var _target := Pose.new()
var _in := Pose.new()  ## pose qui arrive, gardée seulement si elle est plus récente
var _pose := Pose.new()
var _seen := false
var _lift: SpectateLift  ## son ascenseur, rebâti avec la salle
var _screen: Board  ## le grand écran de sa salle reconstruite : son argent, son sac, son stockage
var _status := {}  ## dernier Wire.STATUS reçu (argent, sac, stockage)
var _tools := {}
var _frame := 0


func setup(world: MineFloor, board: Board, watched: int) -> void:
	w = world
	_board = board
	id = watched
	vp.own_world_3d = true
	vp.size = board.res
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.positional_shadow_atlas_16_bits = false  # comme le rendu principal : les biais faibles des projecteurs l'exigent
	add_child(vp)
	vp.add_child(_root)
	_cam.fov = w.player.cam.fov
	var env: Environment = w.env.duplicate()  # petite image : sans les effets les plus chers
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	_cam.environment = env
	vp.add_child(_cam)
	_view_tools()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = w.cube(MineFloor.NUB)
	mm.instance_count = Wire.frag_cap()
	for i in mm.instance_count:
		mm.set_instance_transform(i, _hidden())
	var tint := StandardMaterial3D.new()
	tint.vertex_color_use_as_albedo = true
	_frags = MultiMeshInstance3D.new()
	_frags.multimesh = mm
	_frags.material_override = tint
	_root.add_child(_frags)
	Net.received.connect(_on_message)


## Sa salle est bâtie et on peut la montrer : salle, épreuve ou ascenseur, pas tout à fait brouillé.
func live() -> bool:
	var state := int(view.get("state", -1))
	return is_instance_valid(_room) and _seen and int(view.get("scramble", 0)) < 255 \
		and state in [Wire.View.ROOM, Wire.View.EVENT, Wire.View.ELEVATOR]


func _exit_tree() -> void:
	if _lift:
		_lift.clear()  # son ascenseur nu est hors de l'arbre : rien ne le libérerait
		_lift = null


func _process(delta: float) -> void:
	if not _seen:
		return
	var k := 1.0 - exp(-EASE * delta)
	_pose.pos = _pose.pos.lerp(_target.pos, k)
	_pose.yaw = lerp_angle(_pose.yaw, _target.yaw, k)
	_pose.pitch = lerpf(_pose.pitch, _target.pitch, k)
	var eye := PlayerMovement.STAND_H - 0.2 - _target.crouch * (PlayerMovement.STAND_H - PlayerMovement.CROUCH_H)
	var base := _lift.cabin.position if _target.in_cabin and _lift else Vector3.ZERO
	_cam.position = base + _pose.pos + Vector3(0, eye, 0)
	var riding := int(view.get("state", -1)) == Wire.View.ELEVATOR  # en trajet : la cabine dans sa gaine, sans la salle
	if is_instance_valid(_room):
		_room.visible = not riding
	if _lift:
		_lift.shaft.visible = riding
	_frags.visible = not riding
	_cam.rotation = Vector3(_pose.pitch, _pose.yaw, 0)
	for t in _tools:
		_tools[t].visible = t == _target.tool
	var g := _target.gesture  # coup de pioche, seau renversé : comme en vue joueur (Pickaxe, Bucket)
	_tools[Player.Tool.PICKAXE].rotation.x = Pickaxe.REST - g * 1.6
	_tools[Player.Tool.BUCKET].position = Bucket.REST.lerp(Bucket.POUR_AT, g)
	_tools[Player.Tool.BUCKET].rotation = Bucket.LOOK.lerp(Bucket.POUR, g)
	_frame += 1
	if live() and _board.page == "status" and _frame % 2 == 0 and _board.facing(0.2):
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _on_message(from: int, kind: int, bytes: PackedByteArray) -> void:
	if from != id:
		return
	if kind == Wire.POSE and Wire.read_pose(bytes, _in) and (not _seen or Wire.newer(_in.seq, _target.seq)):
		var t := _target
		_target = _in
		_in = t
		if not _seen or t.in_cabin != _target.in_cabin:  # repère changé (salle ou cabine) : la caméra y saute
			_pose.pos = _target.pos
		if not _seen:
			_seen = true
			_pose.pos = _target.pos
			_pose.yaw = _target.yaw
	elif kind == Wire.VIEW:
		var v := WireView.read_view(bytes)
		if not v.is_empty() and v != view:
			view = v
			changed.emit()
	elif kind == Wire.STATUS:
		var st := Wire.read_status(bytes)
		if not st.is_empty() and st != _status:
			_status = st
			_repaint()
			if st.money != money:
				money = st.money
				changed.emit()
	elif kind == Wire.GRID:
		var g := Wire.read_grid(bytes)
		if not g.is_empty():
			_room_for(g.floor, g.phase)
			_n = g.n
			_stacks = g.cells
			if _grid:
				Neighbors.fill(_grid, _n, _stacks)
	elif kind == Wire.GRID_CELL and _grid:
		var c := Wire.read_cell(bytes)
		if not c.is_empty() and c.index < _stacks.size():
			_stacks[c.index] = c.stack
			Neighbors.fill(_grid, _n, _stacks)
	elif kind == Wire.LIFT and _lift:
		var li := WireView.read_lift(bytes)
		if not li.is_empty():
			_lift.apply(li)
	elif kind == Wire.FRAGS:
		var fr := WireView.read_frags(bytes)
		var mats := Wire.materials()
		for it in fr.get("items", []):
			if it[2] == Wire.GONE:
				_frags.multimesh.set_instance_transform(it[0], _hidden())
			else:
				_frags.multimesh.set_instance_transform(it[0], Transform3D(Basis(), it[1]))
				_frags.multimesh.set_instance_color(it[0], Economy.color(mats[it[2]]))


## Sa salle, rebâtie quand il change d'étage ou de phase ; jamais la surface.
func _room_for(floor_num: int, phase: int) -> void:
	var key := "%d/%d" % [floor_num, phase]
	if key == _key:
		return
	_key = key
	if is_instance_valid(_room):
		_room.queue_free()
	if _lift:
		_lift.clear()
	_room = null
	_lift = null
	_grid = null
	Economy.within(phase, _build.bind(floor_num))
	changed.emit()


func _build(floor_num: int) -> void:
	if Economy.is_surface(floor_num):
		return
	var n := Economy.grid_size(floor_num)
	var half := MineFloor.room_half(n)
	var boss := Economy.is_boss(floor_num)
	var home := w.level
	var doors := w.outer_doors
	_room = Node3D.new()
	_root.add_child(_room)
	w.level = _room
	var label := tr("PRISONER_NAME") % [Net.name_of(id), int(Net.info(id).get("n", 0))]
	w.rival = {"name": label, "money": 0.0, "bag": {}, "storage": {}, "shared": 0, "lit": true}
	RoomBuilder.room(w, floor_num, n, half, false, 0)
	var ex := Extractor.new()
	_room.add_child(ex)
	ex.setup(w, Extractor.reach(floor_num, n, half), boss)
	GridSpots.build(w, Extractor.reach(floor_num, n, half), half, boss)
	FloorLights.build(w, roundi(Extractor.reach(floor_num, n, half) * 2) if boss else n)
	RoomBuilder.stations(w, half)
	if not boss:
		_grid = Neighbors.grid_node(w, _room)
	_lift = SpectateLift.new()
	_lift.build(w, _root, half, w.outer_doors)
	for c in _room.find_children("*", "Node3D", true, false):
		if c is Board:
			_screen = c
	_repaint.call_deferred()  # son argent tout de suite, sans attendre le prochain STATUS
	w.rival = {}
	w.level = home
	w.outer_doors = doors


## Outils tenus, aux places et inclinaisons de la vue joueur (Pickaxe, Bucket, VacuumGun), en formes simples.
func _view_tools() -> void:
	var steel := w.material(Color(0.55, 0.56, 0.6))
	var pick := Node3D.new()
	pick.position = Pickaxe.AT
	_box(pick, Vector3(0.04, 0.5, 0.04), Vector3(0, 0.15, 0), w.material(Color(0.35, 0.24, 0.13)))  # manche
	_box(pick, Vector3(0.05, 0.06, 0.4), Vector3(0, 0.38, -0.08), steel)  # fer
	var bucket := Node3D.new()
	bucket.scale = Vector3.ONE * Bucket.SIZE
	var cyl := CylinderMesh.new()
	cyl.top_radius = Bucket.TOP
	cyl.bottom_radius = Bucket.BOTTOM
	cyl.height = Bucket.H
	RemoteAvatar._part(bucket, cyl, Vector3.ZERO, Vector3.ONE, steel)
	var vac := Node3D.new()
	vac.position = VacuumGun.REST
	RemoteAvatar._part(vac, RemoteAvatar._capsule(0.06, 0.3), Vector3(0, 0, 0.02), Vector3.ONE, steel, Vector3(PI / 2, 0, 0))
	RemoteAvatar._part(vac, RemoteAvatar._capsule(0.035, 0.22), Vector3(0, 0, -0.2), Vector3.ONE, steel, Vector3(PI / 2, 0, 0))
	for t in [[Player.Tool.PICKAXE, pick], [Player.Tool.BUCKET, bucket], [Player.Tool.VACUUM, vac]]:
		_cam.add_child(t[1])
		_tools[t[0]] = t[1]


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Shapes.rounded_box(size)
	m.material_override = mat
	m.position = pos
	parent.add_child(m)


## Grand écran de sa salle reconstruite : son argent, son sac et son stockage (le décor partait de 0).
func _repaint() -> void:
	if not is_instance_valid(_screen) or _status.is_empty():
		return
	_screen.rival.money = _status.money
	_screen.rival.bag = _status.bag
	_screen.rival.storage = _status.storage
	_screen._show("status")
	_screen.screen.bake()


static func _hidden() -> Transform3D:
	return Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -100, 0))
