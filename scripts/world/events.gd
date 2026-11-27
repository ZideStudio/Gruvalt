class_name Events
extends Node
## Événements de salle, sur les étages qui en ont (« event » dans balance.json : difficulté de 1 à 3, dès le -9),
## tirés parmi ceux de l'étage (Economy.event_kinds : sa liste « events », sinon « event_kinds » de la phase).
## Juste avant qu'un largage de blocs ne parte, un événement peut le retenir et commencer, d'autant plus
## probablement que le dernier est loin (events.chances : [secondes sans événement, probabilité]) ; jamais deux fois
## le même d'affilée. Le largage part à sa fin (Blocks.resume). Déroulé commun : RoomEvent.

const KINDS := ["moves", "colors", "fill", "pressure", "targets", "dino", "rain", "freeze", "anomaly"]  # tous ceux qui existent

var w: MineFloor
var idle := 0.0  # temps passé sans événement sur un étage qui en a (s)
var last := ""  # dernier événement joué : il ne revient pas tout de suite
var current: RoomEvent


func _init(world: MineFloor) -> void:
	w = world


func _process(delta: float) -> void:
	if not is_instance_valid(current) and Economy.event_level(w.level_floor) > 0:
		idle += delta


## Avant un largage : true s'il doit attendre (un événement est en cours, ou commence).
func intercept() -> bool:
	if is_instance_valid(current):
		return true
	var level := Economy.event_level(w.level_floor)
	if level == 0 or GameState.tutorial < Tutorial.STEPS.size() or randf() >= chance():
		return false
	return start("", level).is_empty()


## Probabilité qu'un événement commence au prochain largage, d'après le temps passé sans.
func chance() -> float:
	var p := 0.0
	for step in Economy.data.events.chances:
		if idle >= float(step[0]):
			p = float(step[1])
	return p


## Console : l'événement en cours est gagné sur-le-champ ; false s'il n'y en a pas.
func skip() -> bool:
	if not is_instance_valid(current) or current.phase > RoomEvent.Phase.PLAY:
		return false
	current.skip()
	return true


## Lance l'événement kind (au hasard si vide, jamais le dernier joué) à la difficulté level ; renvoie ce qui l'en
## empêche (pour la console), ou "".
func start(kind := "", level := 1) -> String:
	if is_instance_valid(current):
		return "Un événement est déjà en cours"
	if w.elevator.riding or w.elevator._player_near():
		return "Sortez d'abord de l'ascenseur"
	if Economy.is_boss(w.level_floor):
		return "Pas d'événement sur un étage de boss"
	if kind.is_empty():
		var kinds: Array = Economy.event_kinds(w.level_floor)
		var fresh := kinds.filter(func(k): return k != last)
		kind = (fresh if not fresh.is_empty() else kinds).pick_random()
	if not kind in KINDS:
		return "Événement inconnu : %s (%s)" % [kind, ", ".join(PackedStringArray(KINDS))]
	last = kind
	idle = 0.0
	current = _make(kind, clampi(level, 1, 3))
	w.level.add_child(current)
	return ""


## Événement entre deux faces du boss (BossEvent), au hasard parmi kinds (jamais le dernier joué s'il y a le choix), à
## la difficulté level : sans gain ni perte d'argent, il dit seulement s'il est réussi (RoomEvent.ended).
func for_boss(level: int, kinds: Array) -> RoomEvent:
	var pick := kinds.filter(func(k): return k != last and k in KINDS)
	last = pick.pick_random() if not pick.is_empty() else kinds[0]
	current = _make(last, clampi(level, 1, 3))
	current.boss = true
	w.level.add_child(current)
	return current


func _make(kind: String, level: int) -> RoomEvent:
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
	return FillEvent.new(w, level)
