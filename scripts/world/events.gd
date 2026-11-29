class_name Events
extends Node
## Événements de salle, sur les étages qui en ont (« event » dans balance.json : difficulté de 1 à 3, dès le -9),
## tirés parmi ceux de l'étage (Economy.event_kinds : sa liste « events », sinon « event_kinds » de la phase).
## Juste avant qu'un largage de blocs ne parte, un événement peut le retenir et commencer, d'autant plus
## probablement que le dernier est loin (events.chances : [secondes sans événement, probabilité]) ; jamais deux fois
## le même d'affilée. Le largage part à sa fin (Blocks.resume). Déroulé commun : RoomEvent. En groupe, épreuves
## communes : n'importe qui la déclenche, d'après l'attente la plus longue du groupe, et tous ont la leur en même temps
## (EventSync).

const KINDS := ["moves", "colors", "fill", "pressure", "targets", "dino", "rain", "freeze", "anomaly", "echo", "lasers", "flight", "gas", "stealth", "flood"]  # tous ceux qui existent (rangs du réseau : ajouter à la fin)

var w: MineFloor
var idle := 0.0  # temps passé sans événement sur un étage qui en a (s)
var last := ""  # dernier événement joué : il ne revient pas tout de suite
var last_at := -1  # début du dernier événement de salle (ms, Time.get_ticks_msec), -1 : aucun ; ceux d'un boss n'y comptent pas
var current: RoomEvent
var sync: EventSync


func _init(world: MineFloor) -> void:
	w = world
	sync = EventSync.new(self)
	add_child(sync)


func _process(delta: float) -> void:
	if not is_instance_valid(current) and Economy.event_level(w.level_floor) > 0:
		idle += delta


## Avant un largage : true s'il doit attendre (un événement est en cours, ou commence).
func intercept() -> bool:
	if is_instance_valid(current):
		return true
	var level := Economy.event_level(w.level_floor)
	if level == 0 or GameState.tutorial < Tutorial.STEPS.size() or sync.waiting():
		return false
	if sync.active():
		return sync.roll()  # épreuve commune : la nôtre, puis celle des autres
	if randf() >= chance(idle):
		return false
	return start("", level).is_empty()


## Le joueur peut avoir un événement là où il est (tutoriel fini, étage qui en tire, ni boss ni le 0) : il compte dans
## les épreuves communes du groupe.
func eligible() -> bool:
	var f := w.level_floor
	return Economy.event_level(f) > 0 and not Economy.is_boss(f) and not Economy.is_surface(f) \
		and GameState.tutorial >= Tutorial.STEPS.size()


## Ce qui empêche un événement de commencer maintenant, ou "".
func blocked() -> String:
	if is_instance_valid(current):
		return "Un événement est déjà en cours"
	if w.elevator.riding or w.elevator._player_near():
		return "Sortez d'abord de l'ascenseur"
	if Economy.is_boss(w.level_floor):
		return "Pas d'événement sur un étage de boss"
	if is_instance_valid(w.level) and w.level.get_children().any(func(c: Node) -> bool: return c is Arrival):
		return "Étage pas encore découvert"
	return ""


## Tirage pondéré parmi kinds (Economy.event_weight).
static func weighted(kinds: Array) -> String:
	var r := 0.0
	for k in kinds:
		r += Economy.event_weight(k)
	r *= randf()
	for k in kinds:
		r -= Economy.event_weight(k)
		if r < 0.0:
			return k
	return kinds.back()


## Première épreuve d'un ordre de tirage (rangs dans KINDS) que l'étage peut tirer, "" si aucune.
func pick(order: PackedByteArray) -> String:
	var kinds: Array = Economy.event_kinds(w.level_floor)
	for k in order:
		if k < KINDS.size() and KINDS[k] in kinds:
			return KINDS[k]
	return ""


## Temps réel depuis le début du dernier événement de salle (s), INF s'il n'y en a pas eu.
func since_last() -> float:
	return INF if last_at < 0 else (Time.get_ticks_msec() - last_at) / 1000.0


## Probabilité qu'un événement commence au prochain largage, après wait s sans.
func chance(wait: float) -> float:
	var p := 0.0
	for step in Economy.data.events.chances:
		if wait >= float(step[0]):
			p = float(step[1])
	return p


## Console : l'événement en cours est gagné sur-le-champ ; false s'il n'y en a pas.
func skip() -> bool:
	if not is_instance_valid(current) or current.phase > RoomEvent.Phase.PLAY:
		return false
	current.skip()
	return true


## Lance l'événement kind (au hasard si vide, jamais le dernier joué) à la difficulté level ; renvoie ce qui l'en
## empêche (pour la console), ou "". song : numéro de morceau d'Écho (console ; 0 : au hasard) ; shared : graine commune
## du groupe (EventSync : le même morceau pour tous ; -1 : aucune).
func start(kind := "", level := 1, song := 0, shared := -1) -> String:
	var why := blocked()
	if not why.is_empty():
		return why
	if kind.is_empty():
		var kinds: Array = Economy.event_kinds(w.level_floor)
		var fresh := kinds.filter(func(k): return k != last)
		kind = weighted(fresh if not fresh.is_empty() else kinds)
	if not kind in KINDS:
		return "Événement inconnu : %s (%s)" % [kind, ", ".join(PackedStringArray(KINDS))]
	level = clampi(level, 1, 3)
	if song > 0:
		var bad := PianoScore.missing(song, level) if kind == "echo" else "Numéro de morceau : Écho seulement"
		if not bad.is_empty():
			return bad
	last = kind
	idle = 0.0
	last_at = Time.get_ticks_msec()
	current = _make(kind, level, song, shared)
	w.level.add_child(current)
	return ""


## Événement entre deux faces du boss (BossEvent), au hasard parmi kinds (jamais le dernier joué s'il y a le choix), à
## la difficulté level : sans gain ni perte d'argent, il dit seulement s'il est réussi (RoomEvent.ended).
func for_boss(level: int, kinds: Array) -> RoomEvent:
	var pick := kinds.filter(func(k): return k != last and k in KINDS)
	last = weighted(pick) if not pick.is_empty() else kinds[0]
	current = _make(last, clampi(level, 1, 3))
	current.boss = true
	w.level.add_child(current)
	return current


func _make(kind: String, level: int, song := 0, shared := -1) -> RoomEvent:
	match kind:
		"moves":
			return MovesEvent.new(w, level)
		"colors":
			return ColorsEvent.new(w, level)
		"pressure":
			return PressureEvent.new(w, level)
		"targets":
			return TargetsEvent.new(w, level)
		"dino":
			return DinoEvent.new(w, level)
		"rain":
			return RainEvent.new(w, level)
		"freeze":
			return FreezeEvent.new(w, level)
		"anomaly":
			return AnomalyEvent.new(w, level)
		"echo":
			return EchoEvent.new(w, level, song, shared)
		"lasers":
			return LasersEvent.new(w, level)
		"flight":
			return FlightEvent.new(w, level)
		"gas":
			return GasEvent.new(w, level)
		"stealth":
			return StealthEvent.new(w, level)
		"flood":
			return FloodEvent.new(w, level)
	return FillEvent.new(w, level)
