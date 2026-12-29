class_name SurfaceArrival
extends Node
## Arrivée au 0 (Surface), selon le fusible des portes (Fuses.doors). Le bon (depuis la phase 1), leur verrou tient :
## elles forcent sans passer (7 %, trois à cinq fois ; lumière rouge et orange et bouches d'aspiration dès la première),
## alarme, chute vers la phase suivante (ElevatorCrash). Le grillé (fin de la phase 2), et toujours en phase 3 : la
## phrase des vitres écrite et partie (GlassWords.say), elles s'ouvrent en grand (WIDE : un bord reste à saisir) ; toute
## la puissance y passe (pavé, écrans et tableau éteints), les bouches chassent l'air du dehors de la cabine (et
## elles y aspirent aussi tout ce que le joueur porte : ToolStrip, vers la plus proche), et dehors l'air tue
## (OutsideAir). De l'intérieur, on peut les refermer à la main (DoorPull) dès qu'elles sont ouvertes : fermées, leur
## fusible cède (FuseBox.blow), la cabine retrouve son courant, les vitres montrent le vrai dehors et finissent leur
## phrase (GlassWords.after), puis chute douce vers la phase suivante. Sorti avant de les refermer, il est perdu : la
## cabine tombe quand même, mais sans fin ni changement de phase (ElevatorCrash doomed), jusqu'à sa mort. Sans courant
## (fusible des portes déjà cédé) : rien ne bouge, vitres vraies ; « Sage décision », alarme et chute douce. En bêta
## fermée, la partie s'arrête là, la phrase finie, avant que les portes s'ouvrent (EditionEnd).

const OPEN_AFTER := 4.0  # sans mots, attente avant que les portes s'ouvrent en grand (s)
const OPEN_TIME := 1.8
const WIDE := 0.85  # portes grandes ouvertes : part de leur course (le bord des panneaux reste dans l'embrasure)
const SHUT := 0.03  # refermées à moins de ça : verrouillées
const SPRING := 0.05  # entrouvertes, elles se rouvrent d'elles-mêmes (part de la course par s)
const STRIP_AFTER := 1.0  # portes ouvertes, les bouches commencent à aspirer les objets (s)
const STILL := 6.0  # portes sans courant : rien ne bouge, le temps de lire les vitres (s)
const READ := 0.5  # phrase partie, un temps encore (s)

var s: Surface
var w: MineFloor
var amount := 0.0  # ouverture des portes, grandes ouvertes (WIDE) jusqu'à refermées à la main (0)
var _steps := []  # [attente (s), Callable] restants
var _t := 0.0
var _air: OutsideAir
var _wide := false
var _latched := false
var _grips: Array[DoorPull] = []


static func start(surface: Surface) -> SurfaceArrival:
	var a := SurfaceArrival.new()
	a.name = "SurfaceArrival"  # trouvée par le pavé (CabinPower.by_hand)
	a.s = surface
	a.w = surface.w
	surface.add_child(a)
	a._plan()
	return a


func _plan() -> void:
	var e := w.elevator
	e.riding = true  # le pavé ne répond plus
	s.words = GlassWords.say(s)
	var read := s.words.duration() + READ if s.words else 0.0  # les portes attendent que la phrase soit partie
	_steps = [[Elevator.BELL, Callable()]]
	if Fuses.doors() != "stuck" and Edition.over(GameState.phase + 1):  # bêta fermée : elles restent closes, c'est fini
		_steps.append([maxf(OPEN_AFTER, read), EditionEnd.begin.bind(w)])
		return
	match Fuses.doors():
		"wide":
			_steps.append([maxf(OPEN_AFTER, read), _open])
		"":
			_steps.append([maxf(STILL, read), _alarm])
			_steps.append([Surface.ALARM, _fall.bind(true)])
		_:
			e._say(tr("DOORS_JAMMED"), 999.0)
			for k in randi_range(Surface.TRIES.x, Surface.TRIES.y):
				_steps.append([randf_range(0.4, 0.9), _ajar.bind(true)])
				_steps.append([randf_range(0.5, 0.9), _ajar.bind(false)])
			_steps.append([randf_range(0.8, 1.2), _alarm])
			_steps.append([Surface.ALARM, _fall.bind(false)])


func _process(delta: float) -> void:
	if _wide and not _latched and amount < WIDE:
		pull_to(amount + SPRING * delta)
	if _steps.is_empty():
		return
	_t += delta
	if _t >= _steps[0][0]:
		_t = 0.0
		var step: Array = _steps.pop_front()
		if step[1].is_valid():
			step[1].call()


func _ajar(open: bool) -> void:
	var e := w.elevator
	if open and not e.warning():  # dès la première poussée : lumière rouge et orange, bouches qui aspirent dehors
		e.warn(99.0)
		s.draft(true)
	e._set_doors(Surface.AJAR if open else 0.0, 0.35 if open else 0.25)
	if open:
		e.sound.stuck()
		w.sfx.at("doors", _door(), -14.0, 0.15)


## Grand ouvert : la cabine s'éteint, les bouches chassent l'air du dehors et aspirent ce qu'il porte.
func _open() -> void:
	var e := w.elevator
	e.set_powered(false, false)
	amount = WIDE
	e._set_doors(WIDE, OPEN_TIME).finished.connect(func(): _wide = true)
	w.sfx.at("doors", _door(), -6.0, 0.05)
	s.draft(true)
	_air = OutsideAir.new(w)
	s.add_child(_air)
	if GameState.phase >= 2 and not GameState.tool_slots().is_empty():
		GameState.toolbox = "closed"  # aspirés, ils ne sont plus à soi : rien ne les rend ; au réveil, il est dans la caisse
		ToolStrip.run(w, self, func(): return e.purge.mouth_near(w.player.global_position), 0.25, 1.5, STRIP_AFTER)
	for g in e.glass:
		if absf(float(g.get_meta("closed_x"))) < Elevator.DOOR_W / 4:  # panneaux du milieu : leur bord se saisit
			_grips.append(DoorPull.make(self, g, signf(float(g.get_meta("closed_x")))))


## On peut les tirer : grandes ouvertes, pas encore refermées, depuis la cabine ou son seuil (même rentré de dehors :
## trop tard).
func can_pull() -> bool:
	return _wide and not _latched and w.elevator._player_near()


## Portes tirées à la main jusqu'à a (part de leur course) ; refermées, verrouillées.
func pull_to(a: float) -> void:
	amount = clampf(a, 0.0, WIDE)
	var e := w.elevator
	for d in e.glass + e.outer:
		if is_instance_valid(d):
			d.position.x = lerpf(d.get_meta("closed_x"), d.get_meta("open_x"), amount)
	if amount <= SHUT and not _latched:
		_latch()


## Refermées : leur fusible cède, la cabine retrouve son courant, les vitres disent la vérité ; chute douce. Sorti
## avant : le dehors se tait, mais le décompte court toujours (OutsideAir.shut) et la chute ne mène nulle part.
func _latch() -> void:
	_latched = true
	var e := w.elevator
	pull_to(0.0)
	e.is_open = false
	w.sfx.at("land", _door(), -2.0, 0.1)
	w.player.shake(0.3)
	s.draft(false)
	var doomed := is_instance_valid(_air) and _air.out()
	if doomed:
		_air.shut()
	elif is_instance_valid(_air):
		_air.queue_free()
	_free_grips()
	if e.fuses and not Fuses.fixed():
		e.fuses.blow()
	e.set_powered(true, false)
	if not doomed:
		GameState.save_game()
	if is_instance_valid(s.words):
		s.words.clear()
	s.words = GlassWords.after(s)
	_t = 0.0
	_steps = [[(s.words.duration() if s.words else 0.0) + READ, _alarm], [Surface.ALARM, _fall.bind(true, doomed)]]


func _alarm() -> void:
	var e := w.elevator
	e.alarm(99.0)
	e._say(tr("ELEVATOR_FAILURE"), 999.0)
	w.sfx.at("alarm", e.cabin.global_position + Vector3.UP * 2.0, -2.0)
	w.player.shake(0.3)


## soft : chute douce (portes refermées à la main) ; doomed : sorti avant, elle ne mène nulle part (il meurt en route).
func _fall(soft: bool, doomed := false) -> void:
	s.leave()
	ElevatorCrash.start(w, soft, doomed)


## Les prises vivent sur les panneaux de la cabine : retirées avant qu'elle ne reparte.
func _free_grips() -> void:
	for g in _grips:
		if is_instance_valid(g):
			g.queue_free()
	_grips.clear()


func _exit_tree() -> void:
	_free_grips()


func _door() -> Vector3:
	return w.elevator.cabin.global_position + Vector3(0, 1.2, Elevator.HALF.z)
