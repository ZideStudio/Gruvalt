class_name TrialSync
extends Node
## Épreuves communes du groupe (multijoueur, à partir de deux : Net.social) : une épreuve pour tous en même temps.
## Chaque membre qui peut en avoir une là où il est publie l'instant où son attente Trials.idle est partie de zéro
## (donnée de membre `e`, horloge du groupe ; vide sinon). N'importe lequel d'entre eux la déclenche, à ses largages,
## d'après l'attente la plus longue du groupe : un absent ne prive personne, les autres profitent de son ancienneté. Sa
## chance (Trials.chance) est divisée par leur nombre : le groupe en a à peu près aussi souvent qu'un joueur seul. Le
## déclencheur mélange toutes les épreuves du jeu (sa dernière à la fin) et envoie cet ordre (Wire.TRIAL) : chacun y
## prend la première que son étage peut tirer, à sa propre difficulté.
## Reçu, l'ordre n'est suivi que si notre dernière épreuve de salle date d'au moins trials.sync_gap s, en temps réel
## (Trials.since_last : un membre ne peut pas en imposer à la chaîne ; celles d'un boss n'y comptent pas). Le joueur qui
## peut en avoir une là où il est (en trajet : l'étage d'arrivée, déjà construit) voit son attente repartir de zéro ;
## celui qui ne le peut pas (étage de boss, étage sans épreuve d'une phase où il en a déjà atteint) le garde pour plus
## tard.
## Dans les deux cas, l'épreuve commence dès qu'il est hors de l'ascenseur sur un étage qui en tire, sans limite de
## temps ; oubliée au 0 (la phase change) ou si la partie change (drop). Une fois reçu, l'ordre ne dépend plus de
## personne : déconnexions et départs ne changent rien à l'épreuve prévue ni à celle en cours, toutes deux locales.
## Graine commune (shared) : la même configuration pour tous (TrialShare). Commencée moins de LATE s après l'ordre (le
## déclencheur : aussitôt), l'épreuve est synchrone : même déroulé au même instant, à la latence près ; elle a alors un
## repère (tag) dans nos poses : ceux qui ont le même se voient en hologrammes (Holograms, sauf UNSEEN), ceux de la même
## épreuve à tout niveau se retrouvent au classement (rank_key).
## Arrivé dans le groupe depuis moins de trials.join_grace s : ni publié, ni déclencheur, ni suiveur (jamais tiré dans
## une épreuve à peine connecté ; une épreuve déjà en cours ne se rejoint jamais : l'ordre ne part qu'au déclenchement).
## Deux ordres croisés (deux déclencheurs presque en même temps) : la plus petite graine l'emporte ; qui est encore en
## PREP d'une autre (synchrone) la quitte sans animation pour celle-là ; au-delà, chacun garde la sienne.

const DRIFT := 3  ## s d'écart avec notre instant publié avant de le republier (peu de données de membre)
const LATE := 1.0  ## s après l'ordre au-delà desquelles l'épreuve n'est plus synchrone (ascenseur, besoin en cours)
## Épreuves où l'on ne voit pas les autres pendant le jeu (presque immobiles) : seulement au classement, une fois finies.
const UNSEEN := ["anomaly", "echo"]
const DONE := 0x80  ## bit du repère : le joueur a fini (résultat affiché, classement)
const KEY := 0x7F

var ev: Trials
var _order := PackedByteArray()  ## ordre reçu, en attente de pouvoir commencer
var _level := 0  ## niveau imposé par la console du déclencheur (sa première épreuve pour tous), 0 : ordre ordinaire
var _frenzy := false  ## frénésie imposée par la console du déclencheur (TrialFrenzy)
var _phase := 0  ## phase où il est arrivé
var _mark := 0  ## instant publié, 0 : aucun
var _at := 0  ## réception de l'ordre (ms, Time.get_ticks_msec)
var _joined := -1  ## entrée dans le groupe (ms), -1 : hors groupe
var bots := 0  ## faux participants de l'épreuve qui commence (console seule, hors groupe : TrialBots)


func _init(trials: Trials) -> void:
	ev = trials


func _ready() -> void:
	Net.received.connect(_on_message)
	_joined = Time.get_ticks_msec() if Net.in_group() else -1  # déjà dedans au chargement : arrivée aussi
	Net.group_changed.connect(func() -> void: _joined = Time.get_ticks_msec() if Net.in_group() else -1)


func _process(_delta: float) -> void:
	if active():
		_publish()
	elif _mark != 0 or not Net.trial_mark.is_empty():
		_mark = 0
		Net.trial_mark = ""  # épreuves en solo : les autres ne nous comptent plus
	if _order.is_empty():  # une épreuve reçue reste prévue, même hors du groupe
		return
	if GameState.phase != _phase or Economy.is_surface(ev.w.level_floor):
		_order = PackedByteArray()  # le 0, puis une autre mine : elle n'a plus lieu d'être
	elif (_level > 0 or ev.eligible()) and ev.blocked().is_empty():
		var synced := Time.get_ticks_msec() - _at <= LATE * 1000.0
		var kind: String = Trials.KINDS[_order[0]] if _level > 0 else ev.pick(_order)
		var lv := _level if _level > 0 else Economy.trial_level(ev.w.level_floor)
		if ev.start(kind, lv, 0, shared(_order), synced).is_empty():
			ev.frenzy.roll_common(_order, _frenzy)
		_order = PackedByteArray()


## Partie changée (MineFloor.restart : sauvegarde chargée, effacée, remise à zéro) : l'épreuve prévue est oubliée.
func drop() -> void:
	_order = PackedByteArray()
	_level = 0
	_frenzy = false


## Une épreuve reçue attend : aucune autre ne la double, en groupe ou seul.
func waiting() -> bool:
	return not _order.is_empty()


## Épreuves communes : à plusieurs dans un groupe, sauf avec le réglage « Épreuves en solo » (nos épreuves tirées comme
## seul, les ordres du groupe ignorés, rien de publié).
func active() -> bool:
	return Net.social() and not Settings.get_value("solo_trials")


## Largage chez nous, en groupe : chance de déclencher l'épreuve commune, d'après l'attente la plus longue de ceux qui
## peuvent en avoir une, divisée par leur nombre ; true si elle commence (le largage attend sa fin).
func roll() -> bool:
	if waiting() or ev.since_last() < _gap() or fresh():
		return false
	var pool := NetPeople.trial_pool()
	var oldest := int(pool[1])
	var wait := maxf(float(Net.clock() - oldest), ev.idle) if oldest > 0 else ev.idle
	if randf() >= ev.chance(wait) / maxi(int(pool[0]), 1):
		return false
	return trigger().is_empty()


## Déclenche l'épreuve commune (la chance a parlé, ou la console) : la nôtre, puis l'ordre au groupe ; renvoie ce qui
## l'en empêche, ou "" (rien n'est envoyé si la nôtre ne peut pas commencer). first (console) : la nôtre, même si notre
## étage ne la tire pas, et en tête de l'ordre (les autres la prennent si leur étage la tire). forced (console, tests) :
## la même épreuve au même niveau pour tous (level, ou celui de notre étage), quels que soient leur étage et leur attente ;
## seul, count faux participants (TrialBots ; 0 : de 2 à TrialBots.MAX) ; frenzy : la première d'une frénésie, pour tous.
func trigger(first := "", level := 0, forced := false, count := 0, frenzy := false) -> String:
	var ks := range(Trials.KINDS.size())
	var keys := {}  # mélange pondéré : la première que chacun peut tirer l'est selon son poids (Economy.trial_weight)
	for k in ks:
		keys[k] = pow(randf(), 1.0 / Economy.trial_weight(Trials.KINDS[k]))
	ks.sort_custom(func(a: int, b: int) -> bool: return keys[a] > keys[b])
	var i := ks.find(Trials.KINDS.find(ev.last))
	if i >= 0:
		ks.append(ks.pop_at(i))  # jamais deux fois la même d'affilée, si l'on a le choix
	if not first.is_empty() and not first in Trials.KINDS:
		return "Épreuve inconnue : %s (%s)" % [first, ", ".join(PackedStringArray(Trials.KINDS))]
	if frenzy:  # une que tous peuvent jouer, hors Écho (il clôt une frénésie)
		first = TrialFrenzy.line(PackedByteArray(ks)).filter(func(k: String) -> bool: return k != "echo")[0]
	var kind := first if not first.is_empty() else ev.pick(PackedByteArray(ks))
	if forced and kind.is_empty():
		kind = Trials.KINDS[ks[0]]  # étage sans épreuve : la première du mélange
	if not kind.is_empty():  # en tête de l'ordre : imposée (forced) ou première tirée par les étages qui l'ont
		ks.erase(Trials.KINDS.find(kind))
		ks.push_front(Trials.KINDS.find(kind))
	var order := PackedByteArray(ks)
	var lv := level if level > 0 else maxi(Economy.trial_level(ev.w.level_floor), 1 if forced else 0)
	bots = (count if count > 0 else randi_range(2, TrialBots.MAX)) if forced and not active() else 0
	var err := ev.start(kind, lv, 0, shared(order), true)
	bots = 0
	if not err.is_empty():
		return err
	ev.frenzy.roll_common(order, frenzy)
	var bytes := Wire.trial(order, lv if forced else 0, frenzy)
	for id in Net.members():
		Net.send(id, bytes, true)
	_publish(true)
	return ""


func _on_message(from: int, kind: int, bytes: PackedByteArray) -> void:
	if kind != Wire.TRIAL or not active():
		return
	var order := Wire.read_trial(bytes)
	if order.size() != Trials.KINDS.size():
		return
	if Wire.trial_level(bytes) > 0:  # console du déclencheur : imposée, remplace toute autre en attente
		_order = order
		_level = Wire.trial_level(bytes)
		_frenzy = Wire.trial_frenzy(bytes)
		_phase = GameState.phase
		_at = Time.get_ticks_msec()
		return
	if fresh() or NetPeople.trial_mark(from) == 0 or _cross(order):
		return
	if waiting() or is_instance_valid(ev.current) or ev.since_last() < _gap() or not _concerned():
		return
	if ev.eligible():
		ev.idle = 0.0  # notre part de l'épreuve commune, même si elle attend notre sortie de l'ascenseur
		_publish(true)
	_order = order
	_level = 0
	_frenzy = false
	_phase = GameState.phase
	_at = Time.get_ticks_msec()


## Arrivé dans le groupe depuis moins de trials.join_grace s : à l'écart des épreuves communes.
func fresh() -> bool:
	return _joined >= 0 and Time.get_ticks_msec() - _joined < float(Economy.data.trials.join_grace) * 1000.0


## Ordre croisé avec le nôtre : la plus petite graine l'emporte. Notre ordre en attente est remplacé ; notre épreuve
## synchrone encore en PREP (rien n'a commencé : grille qui s'effondre) laisse place à la sienne. Vrai s'il est traité.
func _cross(order: PackedByteArray) -> bool:
	var theirs := shared(order)
	if waiting():
		if theirs < shared(_order) and _level == 0:
			_order = order
		return true
	var cur := ev.current
	if not is_instance_valid(cur) or not cur.share.synced or theirs >= cur.share.common:
		return false
	if cur.phase != RoomTrial.Phase.PREP:
		return true  # trop tard : chacun garde la sienne (repères différents)
	cur.get_parent().remove_child(cur)  # _exit_tree : rien d'entamé à défaire, sans animation
	cur.queue_free()
	ev.current = null
	if ev.start(ev.pick(order), Economy.trial_level(ev.w.level_floor), 0, theirs, true).is_empty():
		ev.frenzy.roll_common(order)
	return true


## L'ordre nous concerne : tutoriel fini, hors du 0 ; là où les épreuves sont possibles (en trajet : l'étage d'arrivée,
## MineFloor.prepare_floor), ou en chemin (étage de boss, étage sans épreuve d'une phase où l'on en a déjà atteint).
func _concerned() -> bool:
	var f := ev.w.level_floor
	if GameState.tutorial < Tutorial.STEPS.size() or Economy.is_surface(f):
		return false
	if ev.eligible() or Economy.is_boss(f):
		return true
	return range(int(Economy.data.floor_min), GameState.max_floor + 1).any(func(g: int) -> bool:
		return Economy.trial_level(g) > 0 and not Economy.is_boss(g))


func _gap() -> float:
	return float(Economy.data.trials.sync_gap)


## Notre donnée `e` : instant où notre attente est partie de zéro, republié seulement s'il dérive (hors épreuve : elle
## n'avance pas pendant) ; vide si l'on ne peut pas avoir d'épreuve.
func _publish(now := false) -> void:
	if not ev.eligible() or fresh():
		_mark = 0
		Net.trial_mark = ""
		return
	var m := Net.clock() - int(ev.idle)
	if now or _mark == 0 or (absi(m - _mark) > DRIFT and not is_instance_valid(ev.current)):
		_mark = m
	Net.trial_mark = str(_mark)


## Graine commune tirée de l'ordre d'une épreuve (le même pour tout le groupe) : Écho y prend le même morceau pour tous.
static func shared(order: PackedByteArray) -> int:
	var h := 0
	for b in order:
		h = (h * 31 + b) % 1000003
	return h


## Repère d'une épreuve commune synchrone dans nos poses (Pose.trial) : 1 + son rang × 3 + niveau − 1, décalé d'un bit
## de la graine (deux ordres successifs ne se confondent pas) ; sous DONE. 0 : aucune.
static func tag(kind: String, level: int, common: int) -> int:
	var rank := Trials.KINDS.find(kind)
	if rank < 0 or common < 0:
		return 0
	var span := Trials.KINDS.size() * 3
	var key := 1 + rank * 3 + clampi(level, 1, 3) - 1
	return key + (span if common & 1 and key + span <= KEY else 0)


## Épreuve d'un repère reçu, "" s'il n'en désigne aucune.
static func kind_of(t: int) -> String:
	var key := t & KEY
	if key == 0:
		return ""
	var rank := ((key - 1) % (Trials.KINDS.size() * 3)) / 3
	return Trials.KINDS[rank] if rank < Trials.KINDS.size() else ""


## Niveau d'un repère reçu (1 à 3), 0 s'il n'en désigne aucun.
static func level_of(t: int) -> int:
	var key := t & KEY
	return 0 if key == 0 else ((key - 1) % (Trials.KINDS.size() * 3)) % 3 + 1


## Repère d'un classement : celui de l'épreuve ramené au niveau 1 (type et bit de graine) : tous les niveaux d'une même
## épreuve s'y retrouvent, un tableau par niveau (TrialRanking.tables).
static func rank_key(t: int) -> int:
	var key := t & KEY
	return key - level_of(t) + 1 if key != 0 else 0


## Un hologramme de repère theirs se montre chez nous (repère mine) : hors épreuve, ceux qui n'en ont pas ; dans une
## épreuve commune, ceux de la même au même niveau (personne pour celles d'UNSEEN) ; ceux qui ont fini, seulement à ceux
## qui ont fini aussi (ils regardent les autres finir : un éliminé ne gêne pas ceux qui jouent encore), et alors tous
## ceux de la même épreuve, à tout niveau : le classement les réunit.
static func meets(mine: int, theirs: int) -> bool:
	if mine == 0 or theirs == 0:
		return mine == theirs
	if mine & DONE != 0 and theirs & DONE != 0:
		return rank_key(mine) == rank_key(theirs)
	if kind_of(mine) in UNSEEN:
		return false
	return mine & KEY == theirs & KEY and (mine & DONE != 0 or theirs & DONE == 0)
