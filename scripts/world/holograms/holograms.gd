class_name Holograms
extends Node3D
## Hologrammes des autres membres du groupe dans notre salle (multijoueur) : un Hologram par membre, quel que soit son
## étage, nourri de ses poses (Wire.POSE, de tout membre) et de ses skins (Wire.LOOK : ses animations d'outil). Pur
## affichage : rien ne touche la partie. Notre salle n'en
## montre pas (open faux : tous se dissolvent) au 0, sur un boss, pendant une épreuve ni pendant notre trajet en cabine ;
## sauf en épreuve commune synchrone (Trials.tag) : seulement ceux de la même, au même niveau, et au classement tous
## ceux qui l'ont finie, à tout niveau (TrialSync.meets, d'après le repère de leurs poses), pseudo seul au-dessus de la
## tête (HologramTag). Au classement, le gagnant (TrialRanking.stars) s'enflamme (HologramView.burn) et garde ses faisceaux,
## sa caméra le suit avant tout autre. L'épreuve dit où les ancrer et qui montrer (RoomTrial.peers : tri en rond).
## Regard direct (le rayon de notre œil passe à moins de AIM m de l'axe d'un corps, à moins de REACH m, sans mur ni
## bloc entre les deux) : ses faisceaux apparaissent, en fondu, depuis la caméra de la salle la plus proche de lui,
## qui le suit (SecurityCams.aims). Un membre qui part (ou nous) : son hologramme repart en pixels vers la caméra la
## plus proche avant d'être libéré (Hologram.leave). Monde principal seulement (MineFloor), jamais une salle voisine ni
## la vue regardée.
## Teinte : la couleur d'hologramme du membre (NetColors, choisie par lui, unique dans le groupe). Masqués : tous
## (réglage `holograms`) ou un membre précis pour la session (hidden, menu Multijoueur) : il repart vers la caméra.
## test : l'hologramme de la console (holo), nos propres poses rejouées ECHO s plus tard, à nos skins, sans groupe.
## Passe après le joueur (process_priority) : sa caméra a bougé, celle des projections la suit à la même image.

const REACH := 30.0
const AIM := 0.4
const SYNC := 1.0  ## s entre deux relevés des membres (arrivées, places, pseudos)
const GATE_DT := 0.1
const ECHO := 3.0
const ECHO_DT := 0.05

var w: MineFloor
var open := false
var hush := false  ## mot de la fin du tutoriel encore affiché : pas encore d'hologramme (InfoTips.tutorial_end)
var test: Hologram
var _by := {}  ## id -> Hologram
var _gone: Array[Hologram] = []  ## partis : leurs pixels repartent encore vers la caméra
var _looks := {}  ## id -> ses skins reçus (WireView.read_look), même avant son hologramme
var _pose := Pose.new()
var _sync := 0.0
var _gate := 0.0
var _echo: Array = []  ## [heure, Pose] : nos poses en attente (test)
var _echo_t := 0.0
var hidden := {}  ## membres masqués par le joueur pour la session (id -> vrai)


func setup(world: MineFloor) -> void:
	w = world
	process_priority = 100
	Net.received.connect(_on_message)
	Net.group_changed.connect(_refresh)
	Net.members_changed.connect(_refresh)
	Net.member_info_changed.connect(func(_id: int) -> void: _refresh())
	Settings.changed.connect(_refresh)


## Hologramme de test (console holo) : nos poses rejouées plus tard. Rend vrai s'il est allumé.
func toggle_test(on: bool) -> bool:
	if is_instance_valid(test):
		_drop(test)
		test = null
	_echo.clear()
	if on:
		test = _make(0, NetColors.of(Net.me()), _title(Net.me()), _status(Net.me()))
		test.dress(WireView.read_look(NetFeed.look_state()))
	return on


func _on_message(id: int, kind: int, bytes: PackedByteArray) -> void:
	if kind == Wire.POSE and _by.has(id) and Wire.read_pose(bytes, _pose):
		_by[id].push(_pose)
	elif kind == Wire.LOOK:
		var lk := WireView.read_look(bytes)
		if not lk.is_empty():
			_looks[id] = lk
			if _by.has(id):
				_by[id].dress(lk)


## Masque (ou remontre) l'hologramme de id pour la session.
func hide_member(id: int, on: bool) -> void:
	if on:
		hidden[id] = true
	else:
		hidden.erase(id)
	_refresh()


## Un hologramme par membre (sauf nous et les masqués), à sa couleur, pseudo à jour.
func _refresh() -> void:
	var ids: Array[int] = Net.members() if Net.in_group() and Settings.get_value("holograms") else ([] as Array[int])
	for id in hidden:
		ids.erase(id)
	for id in _by.keys():
		if id not in ids or id == Net.me():
			_drop(_by[id])
			_by.erase(id)
	var present := Net.members() if Net.in_group() else ([] as Array[int])
	for id in _looks.keys():
		if id not in present:  # masqué : ses skins restent, pour son retour
			_looks.erase(id)
	for id in ids:
		if id == Net.me():
			continue
		if not _by.has(id):
			_by[id] = _make(id, _tint(id), _title(id), _status(id))
			_by[id].dress(_looks.get(id, {}))
		else:
			_by[id].recolor(_tint(id), _title(id), _status(id))


## Teinte d'un membre : sa couleur d'hologramme (NetColors, la même chez tous).
static func _tint(id: int) -> Color:
	return NetColors.of(id)


## Un hologramme qui part : il repart vers la caméra s'il se voit, sinon libéré tout de suite.
func _drop(h: Hologram) -> void:
	if h.leave():
		_gone.append(h)
	else:
		h.queue_free()


func _make(id: int, tint: Color, title: String, status: String) -> Hologram:
	var h := Hologram.new()
	add_child(h)
	h.setup(w, id, tint, title, status)
	return h


## Statut du membre sous son pseudo : titre de son Ascension et son étage (« Vétéran · Étage -7 ») ; le nôtre pour
## le test.
func _status(id: int) -> String:
	var mine := id == Net.me() or not Net.in_group()
	var info := {} if mine else Net.info(id)
	var p := GameState.phase if mine else int(info.get("p", 1))
	var f := GameState.floor_num if mine else int(info.get("f", 0))
	return "%s · %s" % [tr("PHASE_%d" % clampi(p, 1, Economy.PHASES)), tr("FLOOR_N") % f]


## Pseudo Steam du membre (déjà passé par SafeText) ; sans pseudo, son seul n° de prisonnier. Le nôtre pour le test.
func _title(id: int) -> String:
	var mine := id == Net.me() or not Net.in_group()
	var n := Net.my_name() if mine else Net.name_of(id)
	if not n.is_empty() and n != "?":
		return n
	return str(GameState.prisoner if mine else int(Net.info(id).get("n", 0)))


func _process(delta: float) -> void:
	_sync -= delta
	if _sync <= 0.0:
		_sync = SYNC
		_refresh()
		if is_instance_valid(test):
			test.dress(WireView.read_look(NetFeed.look_state()))
	_gate -= delta
	if _gate <= 0.0:
		_gate = GATE_DT
		open = _shows()
	if is_instance_valid(test):
		_feed_test(delta)
	var all: Array = _by.values()
	if is_instance_valid(test):
		all.append(test)
	w.cams.aims.clear()
	var cam := get_viewport().get_camera_3d()
	var mine := w.trials.tag()
	var peers := w.trials.current.peers if is_instance_valid(w.trials.current) else null
	var ranked := is_instance_valid(w.trials.current) and w.trials.current.phase == RoomTrial.Phase.RANK
	for h in _gone.duplicate():
		if cam:
			h.step(open, mine != 0, cam, delta)
		if cam == null or h.ended():
			_gone.erase(h)
			h.queue_free()
	if all.is_empty() or cam == null:
		return
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var best: Hologram = null
	var gap := AIM
	for h: Hologram in all:
		h.peers = peers
		h.ranked = ranked
		h.step(open and TrialSync.meets(mine, h.trial()) and (peers == null or peers.sees(h.id)), mine != 0, cam, delta)
		if h.visible and h.presence * h.near > 0.3:
			var g := h.aim_gap(eye, fwd, REACH)
			if g < gap:
				gap = g
				best = h
	if best and _blocked(eye, best.center()):
		best = null
	var stars := _stars()
	var claimed := {}  ## caméra -> distance de l'hologramme qu'elle suit (un gagnant d'abord : -1)
	for h: Hologram in all:
		var star := stars.has(h.id)
		h.looked = h == best or star
		h.view.burn(star or h.pose().bonus, delta)  # bonus en cours chez lui : même feu, sans les faisceaux
		h.cam = w.cams.nearest(h.center()) if h.visible else null
		if h.cam:
			var d := -1.0 if star else h.cam.global_position.distance_to(h.center())
			if not claimed.has(h.cam) or d < claimed[h.cam]:
				claimed[h.cam] = d
				w.cams.aims[h.cam] = h.center()
		h.shine()


## Hologramme du membre id (0 : celui de test), ou null.
func of(id: int) -> Hologram:
	if id == 0:
		return test if is_instance_valid(test) else null
	return _by.get(id)


## Gagnants du classement en cours (TrialRanking.stars : identifiants, 0 pour l'hologramme de test), pendant sa phase
## RANK seulement.
func _stars() -> Array:
	var cur := w.trials.current
	if not is_instance_valid(cur) or cur.phase != RoomTrial.Phase.RANK or not is_instance_valid(cur.ranking):
		return []
	return cur.ranking.stars()


## Notre salle montre les hologrammes : ni le 0, ni un boss, ni une épreuve (sauf commune et synchrone : ses
## participants), ni un trajet en cabine, ni le tutoriel (jusqu'à la fin de son mot de la fin : hush).
func _shows() -> bool:
	if hush or GameState.tutorial < Tutorial.STEPS.size():
		return false
	if is_instance_valid(w.outdoors) or not is_instance_valid(w.level) or w.elevator.riding:
		return false
	if is_instance_valid(w.trials.current) and w.trials.tag() == 0:
		return false
	return not w.level.get_children().any(func(c: Node) -> bool: return c is BossTrial)


## Un mur ou un bloc entre notre œil et lui.
func _blocked(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Test : notre pose relevée toutes les ECHO_DT s, rendue ECHO s plus tard avec une heure neuve (NetClock).
func _feed_test(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_echo_t -= delta
	if _echo_t <= 0.0:
		_echo_t = ECHO_DT
		var p := Pose.new()
		NetFeed.fill_pose(w, p)
		_echo.append([now, p])
	while not _echo.is_empty() and now - float(_echo[0][0]) >= ECHO:
		var p: Pose = _echo.pop_front()[1]
		p.seq = Time.get_ticks_msec() & 0xFFFF
		p.trial = w.trials.tag()  # notre repère de maintenant : il entre dans l'épreuve avec nous
		test.push(p)
