class_name NetFeed
extends Node
## Ce que notre salle envoie (multijoueur). À tout le groupe : notre pose et nos skins (nos hologrammes chez chacun,
## Holograms ; la silhouette derrière les vitres chez nos voisins présents). Aux voisins présents (même numéro d'étage) : notre grand
## écran (argent, sac, stockage) et notre grille. À ceux qui regardent notre caméra (sur leur
## grand écran) : la même chose, plus l'état de la vue (salle, ascenseur, boss, épreuve) et nos pépites. Rien sans
## destinataire ; un nouveau reçoit tout, puis seulement ce qui change. Le 0 ne se montre pas (le plus gros spoiler) :
## brouillage croissant pendant la montée, total au 0, pendant la chute et jusqu'à la sortie de cabine en bas ; brouillé,
## seul l'état part. Une épreuve ne se montre pas non plus : le groupe a la sienne au même moment (TrialSync) ; commune et
## synchrone, notre pose part quand même à tout le groupe avec son repère (Pose.trial) : seuls ses participants nous y voient
## (Holograms), ni les voisins ni la vue regardée. Décidé ici, chez l'émetteur : rien à débrouiller chez les autres.
## Pose et pépites portent notre heure (NetClock, chez eux : interpolées) ; nos skins (Wire.LOOK) partent une fois à chaque
## membre (et à chaque nouveau spectateur), puis à chaque changement. Grille : comparée case par case à 20 Hz (empreinte entière, sans
## allocation), seules les cases changées partent. Au-delà de CROWD spectateurs, pépites moitié moins souvent et moins
## nombreuses (débit montant borné : Steam relaie tout).

signal watchers_changed  ## quelqu'un commence ou cesse de regarder notre caméra

const POSE_DT := 0.05  ## 20 par seconde
const GRID_DT := 0.05
const STATUS_DT := 1.0
const FRAGS_DT := 0.08
const WATCHERS := 9
const CROWD := 3  ## spectateurs au-delà desquels les pépites partent moins
const SOLO := 1.0  ## s entre deux relevés de notre état hors groupe (DiscordPresence)
const RAMP := 6.0  ## s de montée vers le 0 avant le brouillage le plus fort

var w: MineFloor
var watchers := {}  ## id -> vrai : ceux qui regardent notre caméra
var _known := {}  ## id -> vrai : destinataire qui a déjà tout reçu
var _pose := Pose.new()
var _timers := {"pose": 0.0, "grid": 0.0, "status": 0.0, "frags": 0.0, "look": 0.0}
var _grid := []  ## dernière grille envoyée (piles)
var _grid_key := ""  ## étage, phase et côté de cette grille
var _sigs := PackedInt64Array()  ## empreinte de chaque case envoyée
var _look := PackedByteArray()  ## derniers skins envoyés (Wire.LOOK)
var _looked := {}  ## id -> vrai : membre qui a déjà nos skins
var _status := PackedByteArray()
var _view := PackedByteArray()
var _lift := PackedByteArray()  ## dernier état de l'ascenseur envoyé
var _frags := FeedFrags.new()
var _ramp := 0.0
var _solo := 0.0  ## s depuis le dernier relevé hors groupe
var _fell := false  ## chute vue : brouillé jusqu'à la sortie de cabine


func setup(world: MineFloor) -> void:
	w = world
	Net.watch_asked.connect(_on_watch)
	Net.departed.connect(_forget)
	Net.group_changed.connect(func() -> void:
		if not Net.in_group():
			watchers.clear()
			_known.clear()
			_looked.clear()
			watchers_changed.emit())


func _process(delta: float) -> void:
	if not Net.in_group():
		_solo += delta
		if _solo >= SOLO:
			_tell(_view_state(_solo))
			_solo = 0.0
		return
	for k in _timers:
		_timers[k] -= delta
	var vs := _view_state(delta)
	_tell(vs)
	var scramble: int = vs[1]
	var view := WireView.view(vs[0], GameState.floor_num, vs[2], scramble)
	Net.state = view[1]
	var neighbors := [Net.left, Net.right].filter(func(id: int) -> bool: return Net.present(id))
	var all := watchers.keys()
	for id in neighbors:
		if id not in all:
			all.append(id)
	var hidden := scramble >= 255  # ni pose, ni grille, ni pépites
	_send_pose(scramble)
	_send_look()
	if all.is_empty():
		return
	if _grid_key.is_empty() and not hidden:  # première grille : celle que recevront les nouveaux
		_snapshot()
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
		var st := _status_bytes()
		if st != _status:
			_status = st
			_to(_known.keys(), st)
	for id in all:  # nouveau destinataire : tout l'état d'un coup
		if not _known.has(id):
			_known[id] = true
			Net.send(id, _status_bytes(), true)
			if id in watchers:
				Net.send(id, view, true)
				Net.send(id, look_state(), true)
			if not hidden and not _grid.is_empty():
				Net.send(id, Wire.grid(GameState.floor_num, GameState.phase, _grid_n(), _grid), true)
	if _timers.frags <= 0.0 and not hidden and not watchers.is_empty():
		var crowd := watchers.size() > CROWD
		var dt := FRAGS_DT * (2.0 if crowd else 1.0)
		_timers.frags = dt
		var items := _frags.pick(w, Wire.MAX_FRAGS / (2 if crowd else 1), dt)
		if not items.is_empty():
			_to(watchers.keys(), WireView.frags(Time.get_ticks_msec() & 0xFFFF, items), false)


## Notre pose, 20 fois par seconde : en salle (brouillage nul), à tout le groupe (nos hologrammes chez chacun, notre
## silhouette chez nos voisins) ; brouillée mais pas cachée (montée vers le 0), à ceux qui regardent seulement ;
## cachée (0, chute, boss, épreuve), à personne : nos hologrammes se dissolvent ; en épreuve commune (repère), à tout le
## groupe : ses participants nous y voient. Notre ascenseur à ceux qui regardent.
func _send_pose(scramble: int) -> void:
	var shared := w.trials.tag() != 0
	if _timers.pose > 0.0 or (scramble >= 255 and not shared):
		return
	var to: Array = watchers.keys() if scramble > 0 and not shared else Net.members().filter(func(id: int) -> bool: return id != Net.me())
	if to.is_empty():
		return
	_timers.pose = POSE_DT
	fill_pose(w, _pose)
	_to(to, Wire.pose(_pose), false)
	var lift := _lift_state()
	if lift != _lift and not watchers.is_empty():
		_lift = lift
		_to(watchers.keys(), lift)


func _on_watch(id: int, on: bool) -> void:
	if on and not watchers.has(id) and watchers.size() < WATCHERS:
		watchers[id] = true
		_known.erase(id)
		_frags.sent.clear()  # ses pépites repartent toutes
		_lift = PackedByteArray()  # son ascenseur aussi
	elif not on and watchers.has(id):
		watchers.erase(id)
	else:
		return
	watchers_changed.emit()


func _forget(id: int) -> void:
	_known.erase(id)
	_looked.erase(id)
	if watchers.erase(id):
		watchers_changed.emit()


func _to(ids: Array, bytes: PackedByteArray, reliable := true) -> void:
	for id in ids:
		Net.send(id, bytes, reliable)


## Grille : entière quand elle change d'étage (à tous), sinon les seules cases changées (à ceux qui l'ont déjà).
func _send_grid(all: Array) -> void:
	if _key() != _grid_key:
		_snapshot()
		for id in all:
			_known.erase(id)  # tout repart, grille comprise
		return
	if not is_instance_valid(w.blocks) or is_instance_valid(w.outdoors):
		return
	var cells: Array = w.blocks.field.cells
	for i in mini(cells.size(), _sigs.size()):
		var sig := _sig(cells[i])
		if sig != _sigs[i]:
			_sigs[i] = sig
			_grid[i] = _stack(cells[i])
			_to(_known.keys(), Wire.cell(i, _grid[i]))


## Grille actuelle, ses empreintes et sa clé : ce que recevront les nouveaux.
func _snapshot() -> void:
	_grid = []
	_sigs = PackedInt64Array()
	_grid_key = _key()
	if not is_instance_valid(w.blocks) or is_instance_valid(w.outdoors):
		return
	for cell in w.blocks.field.cells:
		_grid.append(_stack(cell))
		_sigs.append(_sig(cell))


## Pile d'une case, de bas en haut : [indice de matériau, coups reçus bornés].
static func _stack(cell: Array) -> Array:
	var stack := []
	for b in cell:
		if b != null:
			stack.append([FeedFrags.index(b.mat), mini(int(b.hits) * 32, 255)])
	return stack


## Empreinte d'une case (matériau et usure de chaque bloc) : la comparer ne coûte rien.
static func _sig(cell: Array) -> int:
	var h := 0
	for b in cell:
		if b != null:
			h = h * 16384 + FeedFrags.index(b.mat) * 256 + mini(int(b.hits) * 32, 255) + 1
	return h


func _key() -> String:
	return "%d/%d/%d" % [GameState.floor_num, GameState.phase, _grid_n()]


func _grid_n() -> int:
	return w.blocks.field.size if is_instance_valid(w.blocks) else 1


## Notre pose (Wire.POSE) écrite dans into : envoyée aux autres, rejouée par l'hologramme de test (console holo).
static func fill_pose(w: MineFloor, into: Pose) -> void:
	var p := w.player
	into.seq = Time.get_ticks_msec() & 0xFFFF
	into.in_cabin = w.elevator._player_inside()
	var frame: Node3D = w.elevator.cabin if into.in_cabin else w.level  # dans la cabine : position dans la cabine
	into.pos = frame.to_local(p.global_position) if is_instance_valid(frame) else Vector3.ZERO
	into.yaw = p.global_rotation.y
	into.pitch = p.cam.rotation.x
	var span := PlayerMovement.STAND_H - PlayerMovement.CROUCH_H
	into.crouch = clampf((PlayerMovement.STAND_H - p.motion.cap.height) / span, 0.0, 1.0)
	into.on_floor = p.is_on_floor()
	into.sliding = p.motion.sliding
	into.tool = p.tool
	into.inspecting = p.deploy.inspect.t >= 0.0
	into.acting = (p.tool == Player.Tool.VACUUM and p.vac._sucking > 0.0) \
		or (p.tool == Player.Tool.BUCKET and p.bucket.pouring) or (p.tool == Player.Tool.PANINI and p.snacker.eating)
	into.posture = w.needs.posture()
	var flight := w.trials.current as FlightTrial if is_instance_valid(w.trials.current) else null
	into.riding = (is_instance_valid(w.roombots) and w.roombots.ride.carrier() != null) or (flight != null and flight.carries())
	into.strikes = w.blocks.strikes & 3 if w.blocks != null else 0
	into.emote = p.emotes.current
	into.trial = w.trials.tag()
	into.glasses = GameState.glasses()
	into.bonus = w.bonuses.running() and not w.bonuses.halted()
	into.rules = w.trials.needs_rules()
	into.out = w.trials.out()
	var peers := w.trials.current.peers if is_instance_valid(w.trials.current) else null
	into.poke = peers.poke() if peers else 0
	into.settled = peers.settled() if peers else false
	into.gesture = 0.0
	if p.tool == Player.Tool.PANINI:
		into.gesture = p.snacker.progress()
	elif p.tool == Player.Tool.PICKAXE:
		into.gesture = Pickaxe.gesture_of(p.pick.rotation.x)
	elif p.tool == Player.Tool.BUCKET:
		into.gesture = clampf((Bucket.LOOK.x - p.bucket.rotation.x) / (Bucket.LOOK.x - Bucket.POUR.x), 0.0, 1.0)


## Nos skins (Wire.LOOK) à tout le groupe (outils de notre hologramme chez chacun, vue regardée) : à chaque
## changement, et une fois à chaque nouveau membre.
func _send_look() -> void:
	if _timers.look > 0.0:
		return
	_timers.look = STATUS_DT
	var look := look_state()
	var changed := look != _look
	_look = look
	var to := Net.members().filter(func(id: int) -> bool: return id != Net.me() and (changed or not _looked.has(id)))
	for id in to:
		_looked[id] = true
	_to(to, look)


## Nos skins (Wire.LOOK) : celui porté de chaque liste, et le palier de la pioche (couleur de sa tête).
static func look_state() -> PackedByteArray:
	var worn := {}
	for k in WireView.look_lists():
		worn[k] = Cosmetics.worn(k)
	return WireView.look(worn, GameState.pickaxe)


## La présence Discord dit la même chose que ce que voit le groupe.
func _tell(vs: Array) -> void:
	DiscordPresence.view = [vs[0], vs[2]]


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
	if is_instance_valid(w.level) and w.level.get_children().any(func(c: Node) -> bool: return c is BossTrial):
		_ramp = 0.0
		return [Wire.View.BOSS, 255, 0]
	if w.elevator.riding:
		var to: int = w.elevator.ride_target
		_ramp = _ramp + delta if Economy.is_surface(to) else 0.0
		return [Wire.View.ELEVATOR, clampi(roundi(_ramp / RAMP * 230.0), 0, 230), to]
	_ramp = 0.0
	if is_instance_valid(w.trials.current):
		return [Wire.View.TRIAL, 255, 0]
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


## Notre grand écran : argent, sac, stockage, et le remplissage du sac (réservoir de l'aspirateur, vue d'un joueur).
static func _status_bytes() -> PackedByteArray:
	return Wire.status(GameState.money, _counts(GameState.inventory), _counts(GameState.storage),
		float(GameState.bag_count()) / maxi(GameState.bag_capacity(), 1))


static func _counts(d: Dictionary) -> Dictionary:
	var out := {}
	for m in d:
		out[m] = int(d[m].n)
	return out
