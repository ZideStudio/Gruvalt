class_name SpectateView
extends Node
## Vue d'un autre joueur sur notre grand écran (multijoueur) : sa salle reconstruite dans un monde à part (SubViewport,
## comme le cratère vert de Surface), par les mêmes constructeurs en simple décor, à sa taille, aux réglages de sa
## phase et à ses skins (Wire.LOOK : salle, ascenseur, outils), éclairée comme la vraie (lit), avec son ascenseur
## (SpectateLift : cabine, portes, écrans, gaine en trajet). Tout se joue un peu en retard sur une seule horloge
## (NetClock) : sa caméra et ses gestes (PoseBuffer, SpectateHand : ses vrais outils et leurs animations), ses pépites
## (SpectateFrags), et sa grille (SpectateGrid : coups, casse, chutes ; cases appliquées NetClock.DELAY après leur
## arrivée), avec poussière et sons (SpectateFx). Boss, épreuves (le groupe a les siennes en même temps : TrialSync),
## le 0 : brouillé chez lui, il n'envoie plus rien ; on ne bâtit jamais la surface. Rendu selon notre regard
## (SpectateRender : chaque image face à l'écran, peu de dos, rien sans page) ; sans bloom (la petite image repasse
## par le gain de l'écran et le bloom de la vue principale).

signal changed  ## état de sa vue ou son argent : la page du grand écran se refait

var w: MineFloor
var _board: Board
var id := 0
var view := {}  ## dernier état reçu (Wire.VIEW) : state, floor, target, scramble
var money := -1.0  ## dernier argent reçu (Wire.STATUS), -1 : inconnu
var vp := SubViewport.new()
var clock := NetClock.new()
var _cam := Camera3D.new()
var _root := Node3D.new()
var _room: Node3D
var _key := ""  ## étage, phase et skins de la salle construite
var _at := Vector2i(1, 1)  ## étage et phase de la dernière grille
var _grid: SpectateGrid
var _n := 1
var _stacks := []
var _cells := []  ## cases reçues, en attente : [heure d'application, indice, pile]
var _poses := PoseBuffer.new(clock)
var _in := Pose.new()
var _shown := Pose.new()
var _hand := SpectateHand.new()
var _frags: SpectateFrags
var _fx: SpectateFx
var _render: SpectateRender
var _lift: SpectateLift  ## son ascenseur, rebâti avec la salle
var _screen: Board  ## le grand écran de sa salle reconstruite : son argent, son sac, son stockage
var _status := {}  ## dernier Wire.STATUS reçu (argent, sac, stockage)
var _look := {}  ## ses skins (Wire.LOOK) : liste -> id
var _tier := 0  ## palier de sa pioche


func setup(world: MineFloor, board: Board, watched: int) -> void:
	w = world
	_board = board
	id = watched
	vp.own_world_3d = true
	vp.size = board.res
	vp.positional_shadow_atlas_16_bits = false  # comme le rendu principal : les biais faibles des projecteurs l'exigent
	add_child(vp)
	vp.add_child(_root)
	_cam.fov = w.player.cam.fov
	_cam.near = w.player.cam.near
	var env: Environment = w.env.duplicate()  # petite image : sans les effets les plus chers
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	_cam.environment = env
	vp.add_child(_cam)
	_render = SpectateRender.new(vp, w.look.level())
	add_child(_hand)
	_hand.setup(w, _cam)
	_frags = SpectateFrags.new(w, clock)
	_root.add_child(_frags.mmi)
	_fx = SpectateFx.new(w, board, _root)
	Net.received.connect(_on_message)


## Sa salle est bâtie et on peut la montrer : salle ou ascenseur, pas tout à fait brouillé.
func live() -> bool:
	var state := int(view.get("state", -1))
	return is_instance_valid(_room) and not _poses.empty() and int(view.get("scramble", 0)) < 255 \
		and state in [Wire.View.ROOM, Wire.View.ELEVATOR]


## Pour la console (net spectate).
func render_info() -> String:
	return _render.info() + " · pépites animées %d" % _frags._live.size()


func _exit_tree() -> void:
	if _lift:
		_lift.clear()  # son ascenseur nu est hors de l'arbre : rien ne le libérerait
		_lift = null


func _process(delta: float) -> void:
	var now := NetClock.local()
	while not _cells.is_empty() and _cells[0][0] <= now:  # au rythme de sa pose : le bloc réagit quand le fer arrive
		var c: Array = _cells.pop_front()
		if _grid and c[1] < _stacks.size():
			_stacks[c[1]] = c[2]
			_grid.set_cell(c[1], c[2])
	_render.update(delta, live() and _board.page == "status", _board.view_dot())
	_fx.audible = _render.tier != SpectateRender.Tier.OFF
	if _render.tier == SpectateRender.Tier.OFF or not _poses.sample(_shown):
		return
	var riding := int(view.get("state", -1)) == Wire.View.ELEVATOR  # en trajet : la cabine dans sa gaine, sans la salle
	_room.visible = not riding
	_frags.mmi.visible = not riding
	if _lift:
		_lift.shaft.visible = riding
		_lift.step(delta)
	var base := _lift.cabin.position if _shown.in_cabin and _lift else Vector3.ZERO
	_hand.drive(_shown, base, delta)
	if _grid:
		_grid.step(delta)
	_frags.step(delta, _cam.position)


func _on_message(from: int, kind: int, bytes: PackedByteArray) -> void:
	if from != id:
		return
	if kind == Wire.POSE and Wire.read_pose(bytes, _in):
		if _in.trial == 0:  # en épreuve commune : pour ses seuls participants (Holograms) ; sa vue reste brouillée
			_poses.push(_in)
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
			_hand.tank(st.bag, st.fill)
			if st.money != money:
				money = st.money
				changed.emit()
	elif kind == Wire.LOOK:
		var lk := WireView.read_look(bytes)
		if not lk.is_empty() and (lk.skins != _look or lk.tier != _tier):
			_look = lk.skins
			_tier = lk.tier
			_hand.dress(_look, _tier)
			if is_instance_valid(_room):
				_room_for(_at.x, _at.y)  # skin de salle ou d'ascenseur changé : elle se rebâtit
	elif kind == Wire.GRID:
		var g := Wire.read_grid(bytes)
		if not g.is_empty():
			_at = Vector2i(g.floor, g.phase)
			_n = g.n
			_stacks = g.cells
			_cells.clear()
			var key := _key
			_room_for(g.floor, g.phase)
			if _grid and key == _key:  # même salle : la grille seule (rebâtie, elle l'a déjà)
				_grid.set_all(_n, _stacks)
	elif kind == Wire.GRID_CELL and _grid:
		var c := Wire.read_cell(bytes)
		if not c.is_empty():
			_cells.append([NetClock.local() + NetClock.DELAY, c.index, c.stack])
	elif kind == Wire.LIFT and _lift:
		var li := WireView.read_lift(bytes)
		if not li.is_empty():
			_lift.apply(li)
	elif kind == Wire.FRAGS:
		var fr := WireView.read_frags(bytes)
		if not fr.is_empty():
			_frags.apply(fr)


## Sa salle, rebâtie quand il change d'étage, de phase ou de skin de salle ou d'ascenseur ; jamais la surface.
func _room_for(floor_num: int, phase: int) -> void:
	var key := "%d/%d/%s/%s" % [floor_num, phase, _look.get("room", ""), _look.get("elevator", "")]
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
	if _grid:
		_grid.set_all(_n, _stacks)
	changed.emit()


func _build(floor_num: int) -> void:
	if Economy.is_surface(floor_num):
		return
	var n := Economy.grid_size(floor_num)
	var half := MineFloor.ROOM_HALF
	var boss := Economy.is_boss(floor_num)
	var home := w.level
	var doors := w.outer_doors
	var rig := w.rig  # le décor de sa salle ne se note pas dans notre éclairage (RoomLights)
	w.rig = {}
	_room = Node3D.new()
	_root.add_child(_room)
	w.level = _room
	var label := GameState.prisoner_label(Net.name_of(id), int(Net.info(id).get("n", 0)))
	w.rival = {"name": label, "money": 0.0, "bag": {}, "storage": {}, "shared": 0, "lit": true, "look": _look}
	RoomBuilder.room(w, floor_num, n, half, false, 0)
	var ex := Extractor.new()
	_room.add_child(ex)
	ex.setup(w, Extractor.reach(floor_num, n, half), boss)
	GridSpots.build(w, Extractor.reach(floor_num, n, half), half, boss)
	var marks := roundi(Extractor.reach(floor_num, n, half) * 2) if boss else n
	FloorLights.build(w, marks)
	Carpet.build(w, floor_num, marks, half)
	RoomBuilder.stations(w, half)
	RoomSkin.apply(w, floor_num, half)
	if not boss:
		_grid = SpectateGrid.new(w, _room)
		_grid.on_hit = func(pos: Vector3, wear: int) -> void:
			_fx.hit(pos + (_cam.position - pos).normalized() * 0.5, wear)
			if _shown.tool == Player.Tool.PICKAXE:  # son coup, pas celui d'un Roombot
				_hand.shake(0.25)
		_grid.on_break = _fx.broke
	_lift = SpectateLift.new()
	_lift.build(w, _root, half, w.outer_doors)
	for c in _room.find_children("*", "Node3D", true, false):
		if c is Board:
			_screen = c
	_repaint.call_deferred()  # son argent tout de suite, sans attendre le prochain STATUS
	w.rival = {}
	w.rig = rig
	w.level = home
	w.outer_doors = doors


## Grand écran de sa salle reconstruite : son argent, son sac et son stockage (le décor partait de 0).
func _repaint() -> void:
	if not is_instance_valid(_screen) or _status.is_empty():
		return
	_screen.rival.money = _status.money
	_screen.rival.bag = _status.bag
	_screen.rival.storage = _status.storage
	_screen._show("status")
	_screen.screen.bake()
