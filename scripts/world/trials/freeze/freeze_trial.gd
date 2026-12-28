class_name FreezeTrial
extends RoomTrial
## « 1, 2, 3 soleil » : dans le noir, des blocs de la grille (minerais de l'étage, un de haut) tombent partout entre
## le départ et l'arrivée (on les entend), une fois le joueur repoussé devant la porte palière (sans téléportation :
## PlayerMovement.push), et les croix du côté du grand
## écran forment une ligne d'arrivée en travers de la salle. Ni saut ni glissade (Player.grounded), marche ralentie
## (trials.freeze : slow) : on avance à pied, en zigzag entre les blocs. Sur le grand écran (BoardFreeze), le boss en
## 3D compte de dos, à un rythme au hasard, puis « soleil » : il se retourne, visage fâché, et toutes les caméras
## fixent le joueur ; passé le temps de réagir (grace), le moindre pas est vu. Repéré :
## une vie de moins (trials.freeze : lives ; au niveau 3, une seule), il se retourne et le joueur est ramené au
## départ en reprenant son propre chemin à l'envers (là où les blocs le laissent passer). La ligne franchie avant la fin du temps : gagné. Au niveau 3, il feint parfois de se retourner.
## Épreuve commune synchrone : même parcours (FreezeCourse) et même boss pour tous, sur l'horloge de l'épreuve : il ne
## s'arrête pas quand l'un est repéré (visage fâché et retour au départ chez lui seul, qui reprend le cycle en cours).

const RAIN := 1.0  # les blocs tombent du plafond l'un après l'autre, sur tant de secondes, dans le noir
const FALL := 0.55  # chute d'un bloc depuis le plafond (s)
const SETTLE := 0.4  # du dernier bloc posé à la lumière (s)
const READY := 4.0  # épreuve commune : la lumière revient pour tous à cet instant de l'épreuve (s), sauf poussée plus longue
const HOP := 2.5  # petit saut de la poussée (m/s)
const CRUMB := 0.4  # un point du chemin tous les tant de mètres
const LEAD := 0.8  # de la lumière au premier chiffre (s)
const START := 3.0  # départ : à cette distance du mur de la gaine (m)
const FINISH := 6.0  # ligne d'arrivée : à cette distance du mur de l'écran (m)
const TURN := 0.25  # le boss se retourne (s)
const BLUFF := 0.35  # feinte : il ne se retourne qu'à moitié
const TOLERANCE := 0.12  # déplacement permis sous son regard (m)
const ANGRY := 1.2  # le boss fâché, le joueur repéré (s)

enum Step { PUSH, WAIT, COUNT, TURN, WATCH, BACK, CAUGHT }

var step := Step.WAIT
var left := 0.0
var lives := 1
var lives_max := 1
var view := 0.0  # 0 : dos du boss, 1 : sa face
var word := ""  # grand mot de l'écran : chiffre, soleil, repéré
var _t := 0.0  # temps dans l'étape (s)
var _gap := 0.0  # durée de l'étape en cours (s)
var _count := 0  # chiffres annoncés
var _bluff := false  # feinte en cours
var _bluffed := false  # une feinte par décompte
var _since := 0.0  # depuis le « soleil » (s)
var _anchor := Vector3.INF  # place du joueur quand le regard commence à compter
var _back := false  # repéré : renvoyé au départ une fois le boss retourné
var _start := Vector3.ZERO
var _goal := 0.0  # z de la ligne d'arrivée
var _running := false  # le temps compte (après la mise en place)
var _trail: Array[Vector3] = []  # chemin du joueur depuis le départ (coordonnées de l'étage)
var course := FreezeCourse.new()
var _clock := 0.0  # depuis le début de l'épreuve (s) : en commune, l'horloge du boss est la même pour tous
var _angry := 0.0  # épreuve commune : repéré, visage fâché encore tant de s (le boss, lui, poursuit son cycle)
var _pushed := false  # épreuve commune : ramené au départ pendant que le boss poursuit son cycle


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "freeze"
	course.w = world
	add_child(course)  # libéré avec l'épreuve, même jamais commencée
	dim = 0.3


func begin() -> void:
	var r := MineFloor.ROOM_HALF
	_start = Vector3(0, 0, -r + START)
	_goal = r - FINISH
	left = value("time")
	lives_max = int(value("lives"))
	lives = lives_max
	w.player.grounded = true
	w.player.pace = 1.0 / value("slow")
	w.board.show_freeze(self)
	_glow(SCREEN_GREEN)
	venue.set_on(true)
	_shove([to_global(_start)], _setup.bind(r))


## Une poussée vers le départ, le long de points (globaux) : secousse, souffle, petit saut, puis l'élan s'éteint au
## bout (PlayerMovement.push) ; done à l'arrivée.
func _shove(points: Array, done: Callable) -> void:
	if share.synced and _running:
		_pushed = true
	else:
		_go(Step.PUSH)
	var p := w.player
	p.shake(0.8, 0.35)
	w.sfx.ui("whoosh", -2.0)
	if p.is_on_floor():
		p.velocity.y = HOP
	p.motion.push(points, done)


## Joueur arrivé au départ, dans le noir : les blocs tombent du plafond l'un après l'autre (on les entend), la ligne
## d'arrivée se forme, puis la lumière revient et le décompte commence.
func _setup(r: float) -> void:
	course.build(self, r)
	_trail = [_start]
	var loud := 0
	for body in course.rocks:
		var y := body.position.y
		body.position.y = MineFloor.HEIGHT + FreezeCourse.BLOCK
		body.collision_layer = 0
		var drop := body.create_tween()
		drop.tween_interval(share.rng.randf() * RAIN)
		drop.tween_property(body, "position:y", y, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		drop.tween_callback(_landed.bind(body, loud < 10))
		loud += 1
	var tw := create_tween()
	var wait := RAIN + FALL + SETTLE
	tw.tween_interval(maxf(wait, READY - _clock) if share.synced else wait)
	tw.tween_callback(relight)
	tw.tween_callback(venue.set_on.bind(false))
	tw.tween_callback(func():
		_running = true
		_wait(LEAD))


## Repéré : ramené au départ en reprenant son chemin à l'envers.
func _rewind() -> void:
	var back: Array[Vector3] = []
	for k in range(_trail.size() - 1, -1, -1):
		back.append(to_global(_trail[k]))
	_shove(back, _home)


## Revenu au départ : seul, un nouveau décompte ; en commune, il reprend le cycle du boss là où il en est.
func _home() -> void:
	_trail = [_start]
	if _pushed:
		_pushed = false
		_anchor = Vector3.INF
	else:
		_wait(LEAD)


## Un bloc tombé du plafond se pose : solide, un choc (quelques-uns seulement), de la poussière.
func _landed(body: StaticBody3D, loud: bool) -> void:
	body.collision_layer = 1
	if loud:
		w.sfx.at("land", body.global_position, -6.0)
		w.dust(body.global_position + Vector3.DOWN * FreezeCourse.BLOCK * 0.4, MineFloor.GREY)


func play(delta: float) -> void:
	_clock += delta
	if _running:
		left -= delta
	_t += delta
	course.blink()
	if _angry > 0.0:
		_punish(delta)
	if step in [Step.WAIT, Step.COUNT, Step.TURN, Step.WATCH] and not _pushed:
		var p := to_local(w.player.global_position)
		if _trail.is_empty() or p.distance_to(_trail.back()) >= CRUMB:
			_trail.append(p)
	match step:
		Step.WAIT:
			if _t >= _gap:
				_counting()
		Step.COUNT:
			if _t >= _gap:
				_tick()
		Step.TURN:
			_since += delta
			if _bluff:
				view = BLUFF * sin(minf(_t / (TURN * 2.0), 1.0) * PI)
				if _t >= TURN * 2.0:
					_bluff = false
					_go(Step.COUNT, share.rng.randf_range(value("count_min"), value("count_max")))
			else:
				view = minf(_t / TURN, 1.0)
				_watch()
				if step == Step.TURN and _t >= TURN:
					_go(Step.WATCH, share.rng.randf_range(value("watch_min"), value("watch_max")))
		Step.WATCH:
			_since += delta
			_watch()
			if step == Step.WATCH and _t >= _gap:
				_turn_back()
		Step.BACK:
			view = 1.0 - minf(_t / TURN, 1.0)
			if _t >= TURN:
				if _back:
					_back = false
					_rewind()
				else:
					_counting()
		Step.CAUGHT:
			if _t >= ANGRY:
				if lives <= 0 and fail():
					return
				_turn_back()
	if not step in [Step.CAUGHT, Step.PUSH] and not _pushed and _angry <= 0.0 \
			and to_local(w.player.global_position).z >= _goal:
		end(true)
	elif left <= 0.0:
		end(false)


func _go(s: Step, gap := 0.0) -> void:
	step = s
	_t = 0.0
	_gap = gap


func _wait(time: float) -> void:
	word = ""
	view = 0.0
	_go(Step.WAIT, time)


## Nouveau décompte, de dos.
func _counting() -> void:
	_count = 0
	_bluffed = false
	word = ""
	_glow(SCREEN_GREEN)
	_go(Step.COUNT, share.rng.randf_range(value("count_min"), value("count_max")))


## Chiffre suivant (à un rythme au hasard), ou le « soleil » : il se retourne. Avant le 3, parfois une feinte.
func _tick() -> void:
	if _count == 2 and not _bluffed and share.rng.randf() < value("bluff"):
		_bluffed = true
		_bluff = true
		_go(Step.TURN)
		w.sfx.ui("whoosh", -12.0)
		return
	_count += 1
	if _count <= 3:
		word = str(_count)
		w.sfx.ui("step", -6.0)
		_go(Step.COUNT, share.rng.randf_range(value("count_min"), value("count_max")))
		return
	word = tr("TRIAL_FREEZE_SUN")
	_since = 0.0
	_anchor = Vector3.INF
	w.cams.stare = true
	_glow(SCREEN_RED)
	w.sfx.ui("whoosh", -4.0)
	_go(Step.TURN)


## Sous son regard, passé grace (et une fois retourné) : le moindre pas depuis ce moment est vu.
func _watch() -> void:
	if _since < maxf(value("grace"), TURN) or _pushed or _angry > 0.0:
		return
	var p := to_local(w.player.global_position)
	if _anchor == Vector3.INF:
		_anchor = p
	elif Vector2(p.x - _anchor.x, p.z - _anchor.z).length() > TOLERANCE:
		_caught()


func _caught() -> void:
	lives = maxi(lives - 1, 0)
	w.sfx.ui("error", -2.0)
	if share.synced:  # le cycle du boss est celui de tous : seul le joueur est puni
		_angry = ANGRY
		return
	word = tr("TRIAL_FREEZE_CAUGHT")
	_back = lives > 0
	_go(Step.CAUGHT)


## Épreuve commune : visage fâché ANGRY s, puis la fin (plus de vie) ou le retour au départ.
func _punish(delta: float) -> void:
	_angry -= delta
	if _angry > 0.0:
		return
	if lives > 0 or not fail():  # en groupe, perdu : il rejoue depuis le départ jusqu'à la fin
		_rewind()


## Repéré, visage fâché (BoardFreeze).
func caught() -> bool:
	return step == Step.CAUGHT or _angry > 0.0


## Classement (TrialScore) : réussie, le temps mis, puis les vies ; ratée, la distance qui restait jusqu'à la ligne.
func result() -> Vector2:
	if won:
		return Vector2(value("time") - left, lives)
	return Vector2(maxf(_goal - to_local(w.player.global_position).z, 0.0), lives)


func _turn_back() -> void:
	word = ""
	w.cams.stare = false
	w.sfx.ui("whoosh", -10.0)
	_go(Step.BACK)


func _glow(c: Color) -> void:
	if c != _led:
		_led = c
		w.board.leds(true, c)


## Contrôles rendus ; les blocs s'effondrent, la ligne est défaite dans le noir de la fin.
func stop() -> void:
	w.player.grounded = false
	w.player.pace = 1.0
	w.player.motion.push([])
	BlockDamage.crumble(w, course.rocks)  # les blocs s'effondrent l'un après l'autre
	course.rocks.clear()
	w.cams.stare = false
	w.board.freeze = null
	undo_at_end(course.undo)

