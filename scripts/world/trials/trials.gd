class_name Trials
extends Node
## Épreuves de salle, sur les étages qui en ont (« trial » dans balance.json : difficulté de 1 à 3, dès le -9),
## tirés parmi ceux de l'étage (Economy.trial_kinds : sa liste « trials », sinon « trial_kinds » de la phase).
## Juste avant qu'un largage de blocs ne parte, une épreuve peut le retenir et commencer, d'autant plus
## probablement que le dernier est loin (trials.chances : [secondes sans épreuve, probabilité]) ; jamais deux fois
## le même d'affilée. Le largage part à sa fin (Blocks.resume). Déroulé commun : RoomTrial. En groupe, épreuves
## communes : n'importe qui la déclenche, d'après l'attente la plus longue du groupe, et tous ont la leur en même temps
## (TrialSync). Une épreuve peut en ouvrir trois à la suite (frenzy : TrialFrenzy). Aucune ne part pendant un bonus (Bonuses) ; celle d'un autre membre du groupe le met en pause.

const KINDS := ["moves", "colors", "fill", "pressure", "targets", "dino", "rain", "freeze", "anomaly", "echo", "lasers", "flight", "gas", "stealth", "flood", "sort", "cube"]  # tous ceux qui existent (rangs du réseau : ajouter à la fin)

var w: MineFloor
var idle := 0.0  # temps passé sans épreuve sur un étage qui en a (s)
var last := ""  # dernière épreuve jouée : il ne revient pas tout de suite
var last_at := -1  # début du dernière épreuve de salle (ms, Time.get_ticks_msec), -1 : aucun ; ceux d'un boss n'y comptent pas
var current: RoomTrial
var sync: TrialSync
var frenzy: TrialFrenzy


func _init(world: MineFloor) -> void:
	w = world
	frenzy = TrialFrenzy.new(self)
	sync = TrialSync.new(self)
	add_child(sync)


func _process(delta: float) -> void:
	if not is_instance_valid(current) and Economy.trial_level(w.level_floor) > 0:
		idle += delta


## Avant un largage : true s'il doit attendre (une épreuve est en cours, ou commence).
func intercept() -> bool:
	if is_instance_valid(current):
		return true
	var level := Economy.trial_level(w.level_floor)
	if level == 0 or GameState.tutorial < Tutorial.STEPS.size() or sync.waiting() \
			or w.bonuses.busy():
		return false
	if sync.active():
		return sync.roll()  # épreuve commune : la nôtre, puis celle des autres
	if randf() >= chance(idle):
		return false
	if not start("", level).is_empty():
		return false
	frenzy.roll(level)
	return true


## Le joueur peut avoir une épreuve là où il est (tutoriel fini, étage qui en tire, ni boss ni le 0) : il compte dans
## les épreuves communes du groupe.
func eligible() -> bool:
	var f := w.level_floor
	return Economy.trial_level(f) > 0 and not Economy.is_boss(f) and not Economy.is_surface(f) \
		and GameState.tutorial >= Tutorial.STEPS.size()


## Ce qui empêche une épreuve de commencer maintenant, ou "".
func blocked() -> String:
	if is_instance_valid(current):
		return "Une épreuve est déjà en cours"
	if w.needs.busy() or w.needs.tutorial.active():
		return "Le joueur est occupé (besoin)"
	if w.elevator.riding or w.elevator._player_near():
		return "Sortez d'abord de l'ascenseur"
	if Economy.is_boss(w.level_floor):
		return "Pas d'épreuve sur un étage de boss"
	if is_instance_valid(w.level) and w.level.get_children().any(func(c: Node) -> bool: return c is Arrival):
		return "Étage pas encore découvert"
	return ""


## Tirage pondéré parmi kinds (Economy.trial_weight).
static func weighted(kinds: Array) -> String:
	var r := 0.0
	for k in kinds:
		r += Economy.trial_weight(k)
	r *= randf()
	for k in kinds:
		r -= Economy.trial_weight(k)
		if r < 0.0:
			return k
	return kinds.back()


## Celles de kinds que le joueur peut jouer : les cibles demandent l'aspistolet (perdu en phase 3, jusqu'à son rachat).
static func playable(kinds: Array) -> Array:
	return kinds if GameState.owns("vacuum") else kinds.filter(func(k): return k != "targets")


## Difficulté d'une épreuve tirée pour nous seuls : un niveau plus bas tant qu'elle n'a jamais été réussie (découverte).
## Écho a déjà sa progression, par morceau (PianoScore.pick).
static func eased(kind: String, level: int) -> int:
	return level if kind == "echo" or GameState.journal.found.has("won:" + kind) else maxi(level - 1, 1)


## Première épreuve d'un ordre de tirage (rangs dans KINDS) que l'étage peut tirer, "" si aucune.
func pick(order: PackedByteArray) -> String:
	var kinds := playable(Economy.trial_kinds(w.level_floor))
	for k in order:
		if k < KINDS.size() and KINDS[k] in kinds:
			return KINDS[k]
	return ""


## Temps réel depuis le début du dernière épreuve de salle (s), INF s'il n'y en a pas eu.
func since_last() -> float:
	return INF if last_at < 0 else (Time.get_ticks_msec() - last_at) / 1000.0


## Repère de notre épreuve commune en cours (TrialSync.tag, RoomTrial.tag), 0 : aucune.
func tag() -> int:
	return current.tag() if is_instance_valid(current) else 0


## Nous avons perdu l'épreuve commune en cours (Pose.out).
func out() -> bool:
	return is_instance_valid(current) and current.out()


## L'épreuve en cours n'a jamais été réussie et ses règles ne sont pas encore passées (Pose.rules) : en épreuve
## commune, les règles s'affichent alors pour tous (RoomTrial, TrialRanking.needs_rules).
func needs_rules() -> bool:
	return is_instance_valid(current) and current.phase <= RoomTrial.Phase.INTRO \
		and not GameState.journal.found.has("won:" + current.kind)


## Probabilité qu'une épreuve commence au prochain largage, après wait s sans.
func chance(wait: float) -> float:
	var p := 0.0
	for step in Economy.data.trials.chances:
		if wait >= float(step[0]):
			p = float(step[1])
	return p


## Console : l'épreuve en cours est gagnée sur-le-champ ; false s'il n'y en a pas.
func skip() -> bool:
	if not is_instance_valid(current) or current.phase > RoomTrial.Phase.PLAY:
		return false
	current.skip()
	return true


## Boss fui (BossFlee) : l'épreuve en cours est ratée sur-le-champ.
func abort() -> void:
	if is_instance_valid(current):
		current.abort()


## Lance l'épreuve kind (au hasard si vide, jamais le dernier joué) à la difficulté level (tirée au hasard : eased) ; renvoie ce qui l'en
## empêche (pour la console), ou "". song : numéro de morceau d'Écho (console ; 0 : au hasard) ; shared : graine commune
## du groupe (TrialSync : même configuration pour tous, le même morceau d'Écho ; -1 : aucune) ; synced : commencée avec
## l'ordre (TrialShare : repère d'épreuve commune).
func start(kind := "", level := 1, song := 0, shared := -1, synced := false) -> String:
	var why := blocked()
	if not why.is_empty():
		return why
	if kind.is_empty():
		var kinds := playable(Economy.trial_kinds(w.level_floor))
		var fresh := kinds.filter(func(k): return k != last)
		kind = weighted(fresh if not fresh.is_empty() else kinds)
		level = eased(kind, level)
	if not kind in KINDS:
		return "Épreuve inconnue : %s (%s)" % [kind, ", ".join(PackedStringArray(KINDS))]
	level = clampi(level, 1, 3)
	if song > 0:
		var bad := PianoScore.missing(song, level) if kind == "echo" else "Numéro de morceau : Écho seulement"
		if not bad.is_empty():
			return bad
	launch(kind, level, song, shared, synced)
	return ""


## Commence l'épreuve, sans plus rien vérifier ; rush : son rang dans une frénésie (TrialFrenzy.follow).
func launch(kind: String, level: int, song := 0, shared := -1, synced := false, rush := Vector2i.ZERO) -> RoomTrial:
	last = kind
	idle = 0.0
	last_at = Time.get_ticks_msec()
	current = _make(kind, level, song, shared)
	current.share = TrialShare.new(kind, current.level, shared, synced)  # Écho : le niveau de son morceau
	current.rush = rush
	w.level.add_child(current)
	return current


## Épreuve entre deux faces du boss (BossTrial), au hasard parmi kinds (jamais le dernier joué s'il y a le choix), à
## la difficulté level (eased) : sans gain ni perte d'argent, il dit seulement s'il est réussi (RoomTrial.ended). origin : les
## lumières du boss, dont l'épreuve retrouve la couleur d'origine de la salle si elle exige d'y voir clair (RoomTrial.sight).
func for_boss(level: int, kinds: Array, origin: RoomLights = null) -> RoomTrial:
	var pick := kinds.filter(func(k): return k != last and k in KINDS)
	last = weighted(pick) if not pick.is_empty() else kinds[0]
	current = _make(last, eased(last, clampi(level, 1, 3)))
	current.boss = true
	current.origin = origin
	w.level.add_child(current)
	return current


func _make(kind: String, level: int, song := 0, shared := -1) -> RoomTrial:
	match kind:
		"moves":
			return MovesTrial.new(w, level)
		"colors":
			return ColorsTrial.new(w, level)
		"pressure":
			return PressureTrial.new(w, level)
		"targets":
			return TargetsTrial.new(w, level)
		"dino":
			return DinoTrial.new(w, level)
		"rain":
			return RainTrial.new(w, level)
		"freeze":
			return FreezeTrial.new(w, level)
		"anomaly":
			return AnomalyTrial.new(w, level)
		"echo":
			return EchoTrial.new(w, level, song, shared)
		"lasers":
			return LasersTrial.new(w, level)
		"flight":
			return FlightTrial.new(w, level)
		"gas":
			return GasTrial.new(w, level)
		"stealth":
			return StealthTrial.new(w, level)
		"flood":
			return FloodTrial.new(w, level)
		"sort":
			return SortTrial.new(w, level)
		"cube":
			return CubeTrial.new(w, level)
	return FillTrial.new(w, level)
