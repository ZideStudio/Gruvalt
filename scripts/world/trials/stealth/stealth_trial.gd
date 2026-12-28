class_name StealthTrial
extends RoomTrial
## « Infiltration » : dans un noir, le joueur est poussé vers son départ (devant la porte palière), puis des blocs à
## pépites d'or (TrialBlocks, cassables en hits coups) tombent du plafond l'un après l'autre partout dans la salle, et
## quatre caméras (SweepCam), pendues au plafond près des projecteurs, se mettent à balayer le sol, chacune selon son
## schéma ; la lumière revient. Tout casser avant la fin du temps sans rester plus de grace secondes dans une tache
## rouge : repéré, l'alarme sonne, les caméras fixent le joueur, une vie de moins et il est repoussé hors de la tache.
## Le placement est vérifié (StealthPlan) : chaque bloc se casse depuis une case voisine libre assez longtemps,
## atteignable du départ ; sinon il change de place, et en dernier recours les taches rétrécissent. Les leviers : nombre
## de blocs, taille des taches ; le balayage, lent, se laisse comprendre. À la fin, blocs et caméras partent dans le noir.

const BLOCK_GAP := 3.0  # écart entre deux blocs (m)
const WALL := 3.5  # blocs loin des murs (m)
const START := 3.0  # départ : à cette distance du mur de la gaine (m)
const MARGIN := 1.2  # temps offert en plus des coups, dans une fenêtre libre (s)
const STARE := 1.4  # les caméras fixent le joueur repéré (s)
const SAFE := 1.6  # répit après avoir été repéré (s)
const KNOCK := 6.0  # repoussé hors de la tache (m/s)
const TRIES := 40
const RAIN := 1.2  # les blocs tombent du plafond l'un après l'autre, sur tant de secondes, dans le noir
const FALL := 0.55  # chute d'un bloc (s)
const SETTLE := 0.4  # du dernier bloc posé à la lumière (s)
const HOP := 2.5  # petit saut de la poussée (m/s)
const INSET := 0.9  # caméra décalée de son projecteur vers le milieu de la salle (m)
const ORE := "gold"
const READY := 4.0  # épreuve commune : la lumière revient pour tous à cet instant du jeu (s), sauf poussée plus longue
const GLOW := Color(1.0, 0.74, 0.25)  # lueur des pépites d'or : on voit les blocs de loin, dans le noir

var cams: Array[SweepCam] = []
var blocks: Array[StaticBody3D] = []
var total := 0
var broken := 0
var lives := 3
var left := 0.0
var _t := 0.0
var _seen := 0.0  # temps passé dans une tache (s)
var _safe := 0.0
var _stare := 0.0
var _half := 10.0
var _start := Vector3.ZERO
var _running := false


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "stealth"
	dim = 0.12


func begin() -> void:
	_half = MineFloor.ROOM_HALF
	lives = int(value("lives"))
	left = value("time")
	_start = Vector3(0.0, 0.0, -_half + START)
	venue.set_on(true)
	var p := w.player
	p.shake(0.8, 0.35)
	w.sfx.ui("whoosh", -2.0)
	if p.is_on_floor():
		p.velocity.y = HOP
	p.motion.push([to_global(_start)], _setup)


## Joueur au départ, dans le noir : les caméras, puis les blocs qui tombent l'un après l'autre (on les entend) ; la
## lumière revient et l'épreuve commence.
func _setup() -> void:
	var b := _half - GridSpots.WALL_GAP
	var patterns := [SweepCam.Pattern.LINE, SweepCam.Pattern.CIRCLE, SweepCam.Pattern.EIGHT, SweepCam.Pattern.PAUSE]
	share.mix(patterns)
	var corners := [Vector3(-b, 0, -b), Vector3(b, 0, -b), Vector3(-b, 0, b), Vector3(b, 0, b)]
	for k in corners.size():
		var corner: Vector3 = corners[k]
		var at := corner - corner.normalized() * INSET + Vector3.UP * (MineFloor.HEIGHT - SweepCam.ROD)
		var c := SweepCam.new()
		add_child(c)
		var middle := corner * 0.5  # le milieu de son quart de salle
		c.setup(w, at, patterns[k], middle, _half * 0.3, value("cone"), value("sweep"), share.rng)
		cams.append(c)
	_place(int(value("blocks")))
	var loud := 0
	for body in blocks:
		var y := body.position.y
		body.position.y = MineFloor.HEIGHT + MineFloor.CELL
		body.collision_layer = 0
		var drop := body.create_tween()
		drop.tween_interval(share.rng.randf() * RAIN)
		drop.tween_property(body, "position:y", y, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		drop.tween_callback(_landed.bind(body, loud < 10))
		loud += 1
	var tw := create_tween()
	var wait := RAIN + FALL + SETTLE
	tw.tween_interval(maxf(wait, READY - _t) if share.synced else wait)  # caméras sur _t : la même horloge pour tous
	tw.tween_callback(relight)
	tw.tween_callback(venue.set_on.bind(false))
	tw.tween_callback(func(): _running = true)


func _landed(body: StaticBody3D, loud: bool) -> void:
	body.collision_layer = 1
	if loud:
		w.sfx.at("land", body.global_position, -6.0)
		w.dust(body.global_position + Vector3.DOWN * MineFloor.CELL * 0.4, MineFloor.GREY)


## Les blocs : au hasard (ni sur un meuble, ni trop près les uns des autres), puis vérifiés par le plan ; ceux qu'on
## ne pourrait pas casser changent de place ; en dernier recours, les taches rétrécissent.
func _place(n: int) -> void:
	var need := int(value("hits")) * w.player.swing_cooldown() + MARGIN
	var spots: Array = []
	for i in n:
		spots.append(_spot(spots))
	for round in 4:
		var plan := StealthPlan.new(cams, _half)
		for attempt in TRIES:
			var bad := plan.failing(spots, _start, need, _half)
			if bad.is_empty():
				break
			for i in bad:
				spots[i] = _spot(spots)
		if plan.failing(spots, _start, need, _half).is_empty():
			break
		for c in cams:  # trop serré : les taches rétrécissent un peu
			c.radius *= 0.88
	for p in spots:
		var body := TrialBlocks.make(w, self, p, int(value("hits")), _broken, ORE)
		var glow := OmniLight3D.new()  # tombe avec lui, part avec lui
		glow.light_color = GLOW
		glow.light_energy = 1.3
		glow.omni_range = 3.2
		glow.light_volumetric_fog_energy = 0.0
		glow.light_cull_mask = MineFloor.ROOM_LIGHTS
		glow.position.y = 0.75
		body.add_child(glow)
		blocks.append(body)
	total = blocks.size()


func _spot(taken: Array) -> Vector3:
	var space := w.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 1.6
	probe.shape = box
	probe.collision_mask = 1
	var lim := _half - WALL
	var p := Vector3.ZERO
	for t in 60:
		p = Vector3(share.rng.randf_range(-lim, lim), 0.0, share.rng.randf_range(-lim, lim))
		if p.distance_to(_start) < BLOCK_GAP or taken.any(func(o: Vector3) -> bool: return o.distance_to(p) < BLOCK_GAP):
			continue
		probe.transform = Transform3D(Basis(), w.level.to_global(p + Vector3.UP * 0.9))
		if space.intersect_shape(probe, 1).is_empty():
			break
	return p


func _broken(_body: StaticBody3D) -> void:
	broken += 1


## Classement (TrialScore) : réussie, le temps mis, puis les vies ; ratée, les blocs cassés, puis les vies.
func result() -> Vector2:
	return Vector2(value("time") - left, lives) if won else Vector2(broken, lives)


func play(delta: float) -> void:
	_t += delta
	for c in cams:
		c.stare = _stare > 0.0
		c.step(_t, delta)
	if not _running:
		screen(tr("TRIAL_STEALTH_BLOCKS") % [0, maxi(total, 0)], SCREEN_BLUE, WHITE)
		return
	left -= delta
	_safe = maxf(_safe - delta, 0.0)
	_stare = maxf(_stare - delta, 0.0)
	var me := w.level.to_local(w.player.global_position)
	var inside: SweepCam = null
	for c in cams:
		if c.covers(me):
			inside = c
	_seen = _seen + delta if inside and _safe <= 0.0 else 0.0
	if _seen > value("grace"):
		_spotted(inside, me)
	if broken >= total:
		end(true)
		return
	if lives <= 0 and fail():
		return
	if left <= 0.0:
		end(false)
		return
	var sub := tr("TRIAL_LASERS_LIVES") % lives + "  ·  " + clock(left)
	if _stare > 0.0:
		screen(tr("TRIAL_FREEZE_CAUGHT"), SCREEN_RED, WHITE, false, sub)
	else:
		var bg := SCREEN_ORANGE if _seen > 0.0 else SCREEN_BLUE
		screen(tr("TRIAL_STEALTH_BLOCKS") % [broken, total], bg, WHITE, false, sub)


func _spotted(c: SweepCam, me: Vector3) -> void:
	lives = maxi(lives - 1, 0)
	_seen = 0.0
	_safe = SAFE
	_stare = STARE
	w.sfx.ui("alarm", -6.0)
	w.player.shake(0.4)
	var away := Vector3(me.x - c.foot().x, 0.0, me.z - c.foot().z)
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	w.player.motion.knock(w.player, away * KNOCK + Vector3.UP * 2.5)


## Fin : les blocs s'effondrent ; caméras et taches partent dans le noir de la fin.
func stop() -> void:
	w.player.motion.push([])
	_running = false
	if exiting:
		return
	BlockDamage.crumble(w, blocks.filter(func(b): return is_instance_valid(b)))
	blocks.clear()
	undo_at_end(_clear)


func _clear() -> void:
	for c in cams:
		c.queue_free()
	cams.clear()
