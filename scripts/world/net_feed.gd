class_name NetFeed
extends Node
## Ce que notre salle envoie (multijoueur). Aux voisins présents (même numéro d'étage) : notre pose (silhouette derrière
## les vitres), notre grand écran (argent, sac, stockage) et notre grille. À ceux qui regardent notre caméra (sur leur
## grand écran) : la même chose, plus l'état de la vue (salle, ascenseur, boss, épreuve) et nos pépites. Rien sans
## destinataire ; un nouveau reçoit tout, puis seulement ce qui change. Le 0 ne se montre pas (le plus gros spoiler) :
## brouillage croissant pendant la montée, total au 0, pendant la chute et jusqu'à la sortie de cabine en bas ; brouillé,
## seul l'état part. Une épreuve ne se montre pas non plus : le groupe a la sienne au même moment (EventSync). Décidé ici, chez l'émetteur : rien à débrouiller chez les autres.

signal watchers_changed  ## quelqu'un commence ou cesse de regarder notre caméra

const POSE_DT := 0.05  ## 20 par seconde
const GRID_DT := 0.2
const STATUS_DT := 1.0
const FRAGS_DT := 0.1
const WATCHERS := 9
const MOVED := 0.02  ## m : une pépite qui a moins bougé est tenue pour immobile
const SWEEP := 12  ## pépites immobiles renvoyées à chaque envoi (rattrape un paquet perdu)
const RAMP := 6.0  ## s de montée vers le 0 avant le brouillage le plus fort

var w: MineFloor
var watchers := {}  ## id -> vrai : ceux qui regardent notre caméra
var _known := {}  ## id -> vrai : destinataire qui a déjà tout reçu
var _pose := Pose.new()
var _timers := {"pose": 0.0, "grid": 0.0, "status": 0.0, "frags": 0.0}
var _grid := []  ## dernière grille envoyée (piles)
var _grid_key := ""  ## étage, phase et côté de cette grille
var _status := PackedByteArray()
var _view := PackedByteArray()
var _lift := PackedByteArray()  ## dernier état de l'ascenseur envoyé
var _frags := {}  ## pépite (indice du pool) -> [position, matériau] envoyés
var _sweep := 0
var _frag_seq := 0
var _ramp := 0.0
var _fell := false  ## chute vue : brouillé jusqu'à la sortie de cabine


func setup(world: MineFloor) -> void:
	w = world
	Net.watch_asked.connect(_on_watch)
	Net.departed.connect(_forget)
	Net.group_changed.connect(func() -> void:
		if not Net.in_group():
			watchers.clear()
			_known.clear()
			watchers_changed.emit())


func _process(delta: float) -> void:
	if not Net.in_group():
		return
	for k in _timers:
		_timers[k] -= delta
	var vs := _view_state(delta)
	var scramble: int = vs[1]
	var view := WireView.view(vs[0], GameState.floor_num, vs[2], scramble)
	Net.state = view[1]
	var neighbors := [Net.left, Net.right].filter(func(id: int) -> bool: return Net.present(id))
	var all := watchers.keys()
	for id in neighbors:
		if id not in all:
			all.append(id)
	if all.is_empty():
		return
	var hidden := scramble >= 255  # ni pose, ni grille, ni pépites
	if _grid_key.is_empty() and not hidden:  # première grille : celle que recevront les nouveaux
		_grid = _cells()
		_grid_key = _key()
	for id in _known.keys():
		if id not in all:
			_known.erase(id)
	if view != _view:
		_view = view
		_to(watchers.keys(), view)
	if _timers.grid <= 0.0 and not hidden:
		_timers.grid = GRID_DT
		_send_grid(all)
	if _timers.status <= 0.0:
		_timers.status = STATUS_DT
		var st := Wire.status(GameState.money, _counts(GameState.inventory), _counts(GameState.storage))
		if st != _status:
			_status = st
			_to(_known.keys(), st)
	for id in all:  # nouveau destinataire : tout l'état d'un coup
		if not _known.has(id):
			_known[id] = true
			Net.send(id, Wire.status(GameState.money, _counts(GameState.inventory), _counts(GameState.storage)), true)
			if id in watchers:
				Net.send(id, view, true)
			if not hidden and not _grid.is_empty():
				Net.send(id, Wire.grid(GameState.floor_num, GameState.phase, _grid_n(), _grid), true)
	if _timers.pose <= 0.0 and (scramble == 0 or not hidden):
		_timers.pose = POSE_DT
		_fill_pose()
		var bytes := Wire.pose(_pose)
		_to(watchers.keys() if scramble > 0 else all, bytes, false)  # brouillé : plus rien aux voisins
		var lift := _lift_state()
		if lift != _lift and not watchers.is_empty():
			_lift = lift
			_to(watchers.keys(), lift)
	if _timers.frags <= 0.0 and not hidden and not watchers.is_empty():
		_timers.frags = FRAGS_DT
		var items := _frag_items()
		if not items.is_empty():
			_frag_seq += 1
			_to(watchers.keys(), WireView.frags(_frag_seq, items), false)


func _on_watch(id: int, on: bool) -> void:
	if on and not watchers.has(id) and watchers.size() < WATCHERS:
		watchers[id] = true
		_known.erase(id)
		_frags.clear()  # ses pépites repartent toutes
		_lift = PackedByteArray()  # son ascenseur aussi
	elif not on and watchers.has(id):
		watchers.erase(id)
	else:
		return
	watchers_changed.emit()


func _forget(id: int) -> void:
	_known.erase(id)
	if watchers.erase(id):
		watchers_changed.emit()


func _to(ids: Array, bytes: PackedByteArray, reliable := true) -> void:
	for id in ids:
		Net.send(id, bytes, reliable)


## Grille : entière quand elle change d'étage (à tous), sinon les seules cases changées (à ceux qui l'ont déjà).
func _send_grid(all: Array) -> void:
	var cells := _cells()
	var key := _key()
	if key != _grid_key:
		_grid_key = key
		_grid = cells
		for id in all:
			_known.erase(id)  # tout repart, grille comprise
		return
	for i in cells.size():
		if i < _grid.size() and cells[i] != _grid[i]:
			_to(_known.keys(), Wire.cell(i, cells[i]))
	_grid = cells


## Piles de la grille, de bas en haut : [indice de matériau, coups reçus bornés].
func _cells() -> Array:
	var out := []
	if not is_instance_valid(w.blocks) or is_instance_valid(w.outdoors):
		return out
	var mats := Wire.materials()
	for cell in w.blocks.field.cells:
		var stack := []
		for b in cell:
			if b != null:
				stack.append([maxi(mats.find(b.mat), 0), mini(int(b.hits) * 32, 255)])
		out.append(stack)
	return out


func _key() -> String:
	return "%d/%d/%d" % [GameState.floor_num, GameState.phase, _grid_n()]


func _grid_n() -> int:
	return w.blocks.field.size if is_instance_valid(w.blocks) else 1


func _fill_pose() -> void:
	var p := w.player
	_pose.seq += 1
	_pose.in_cabin = w.elevator._player_inside()
	var frame: Node3D = w.elevator.cabin if _pose.in_cabin else w.level  # dans la cabine : position dans la cabine
	_pose.pos = frame.to_local(p.global_position) if is_instance_valid(frame) else Vector3.ZERO
	_pose.yaw = p.global_rotation.y
	_pose.pitch = p.cam.rotation.x
	var span := PlayerMovement.STAND_H - PlayerMovement.CROUCH_H
	_pose.crouch = clampf((PlayerMovement.STAND_H - p.motion.cap.height) / span, 0.0, 1.0)
	_pose.on_floor = p.is_on_floor()
	_pose.sliding = p.motion.sliding
	_pose.tool = p.tool
	_pose.gesture = 0.0
	if p.tool == Player.Tool.PICKAXE:
		_pose.gesture = clampf((Pickaxe.REST - p.pick.rotation.x) / 1.6, 0.0, 1.0)
	elif p.tool == Player.Tool.BUCKET:
		_pose.gesture = clampf((Bucket.LOOK.x - p.bucket.rotation.x) / (Bucket.LOOK.x - Bucket.POUR.x), 0.0, 1.0)


## Pépites qui ont bougé (les plus proches de notre caméra d'abord), celles parties, et quelques immobiles en rappel.
func _frag_items() -> Array:
	var level := w.level
	var mats := Wire.materials()
	var items := []
	for i in w.pool.size():
		var f: Fragment = w.pool[i]
		if f.active and is_instance_valid(level):
			var pos := level.to_local(f.global_position)
			var m := maxi(mats.find(f.mat), 0)
			var last = _frags.get(i)
			if last == null or last[1] != m or (last[0] as Vector3).distance_to(pos) > MOVED:
				items.append([i, pos, m])
		elif _frags.has(i):
			items.append([i, Vector3.ZERO, Wire.GONE])
	if items.size() > Wire.MAX_FRAGS:
		var eye := level.to_local(w.player.cam.global_position)
		items.sort_custom(func(a: Array, b: Array) -> bool: return a[1].distance_squared_to(eye) < b[1].distance_squared_to(eye))
		items.resize(Wire.MAX_FRAGS)
	var keys := _frags.keys()
	var have := {}
	for it in items:
		have[it[0]] = true
	for _k in mini(SWEEP, keys.size()):
		if items.size() >= Wire.MAX_FRAGS:
			break
		_sweep = (_sweep + 1) % keys.size()
		var i: int = keys[_sweep]
		if not have.has(i):
			items.append([i, _frags[i][0], _frags[i][1]])
	for it in items:
		if it[2] == Wire.GONE:
			_frags.erase(it[0])
		else:
			_frags[it[0]] = [it[1], it[2]]
	return items


## État de notre vue : [état (Wire.View), brouillage 0-255, cible]. Le 0, la chute puis la cabine en bas, tout un
## boss (ses épreuves comprises) et toute épreuve : brouillage total. La montée vers le 0 se brouille peu à peu ; les
## autres trajets se voient.
func _view_state(delta: float) -> Array:
	var crashing := w.elevator.get_children().any(func(c: Node) -> bool: return c is ElevatorCrash)
	if crashing or is_instance_valid(w.outdoors):
		_fell = _fell or crashing
		_ramp = 0.0
		return [Wire.View.SCRAMBLED, 255, 0]
	if _fell:
		if w.elevator._player_inside():
			return [Wire.View.SCRAMBLED, 255, 0]
		_fell = false
	if is_instance_valid(w.level) and w.level.get_children().any(func(c: Node) -> bool: return c is BossEvent):
		_ramp = 0.0
		return [Wire.View.BOSS, 255, 0]
	if w.elevator.riding:
		var to: int = w.elevator.ride_target
		_ramp = _ramp + delta if Economy.is_surface(to) else 0.0
		return [Wire.View.ELEVATOR, clampi(roundi(_ramp / RAMP * 230.0), 0, 230), to]
	_ramp = 0.0
	if is_instance_valid(w.events.current):
		return [Wire.View.EVENT, 255, 0]
	return [Wire.View.ROOM, 0, 0]


## Notre ascenseur : ouverture des portes (cabine, palier), hauteur de la cabine, étage affiché, saisie au pavé.
func _lift_state() -> PackedByteArray:
	var e := w.elevator
	return WireView.lift(_opening(e.glass), _opening(e.outer), e.cabin.position.y, e._shown_floor, e.entry)


## Ouverture d'une paire de portes (0 fermée, 1 ouverte), d'après la première.
static func _opening(doors: Array) -> float:
	for d in doors:
		if is_instance_valid(d) and d.has_meta("open_x"):
			var shut: float = d.get_meta("closed_x")
			var wide: float = d.get_meta("open_x")
			return clampf((d.position.x - shut) / (wide - shut), 0.0, 1.0) if wide != shut else 0.0
	return 0.0


static func _counts(d: Dictionary) -> Dictionary:
	var out := {}
	for m in d:
		out[m] = int(d[m].n)
	return out
