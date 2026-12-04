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

const DRIFT := 3  ## s d'écart avec notre instant publié avant de le republier (peu de données de membre)

var ev: Trials
var _order := PackedByteArray()  ## ordre reçu, en attente de pouvoir commencer
var _phase := 0  ## phase où il est arrivé
var _mark := 0  ## instant publié, 0 : aucun


func _init(trials: Trials) -> void:
	ev = trials


func _ready() -> void:
	Net.received.connect(_on_message)


func _process(_delta: float) -> void:
	if Net.in_group():
		_publish()
	else:
		_mark = 0
	if _order.is_empty():  # une épreuve reçue reste prévue, même hors du groupe
		return
	if GameState.phase != _phase or Economy.is_surface(ev.w.level_floor):
		_order = PackedByteArray()  # le 0, puis une autre mine : elle n'a plus lieu d'être
	elif ev.eligible() and ev.blocked().is_empty():
		ev.start(ev.pick(_order), Economy.trial_level(ev.w.level_floor), 0, shared(_order))
		_order = PackedByteArray()


## Partie changée (MineFloor.restart : sauvegarde chargée, effacée, remise à zéro) : l'épreuve prévue est oubliée.
func drop() -> void:
	_order = PackedByteArray()


## Une épreuve reçue attend : aucune autre ne la double, en groupe ou seul.
func waiting() -> bool:
	return not _order.is_empty()


## Épreuves communes : à plusieurs dans un groupe.
func active() -> bool:
	return Net.social()


## Largage chez nous, en groupe : chance de déclencher l'épreuve commune, d'après l'attente la plus longue de ceux qui
## peuvent en avoir une, divisée par leur nombre ; true si elle commence (le largage attend sa fin).
func roll() -> bool:
	if waiting() or ev.since_last() < _gap():
		return false
	var pool := NetPeople.trial_pool()
	var oldest := int(pool[1])
	var wait := maxf(float(Net.clock() - oldest), ev.idle) if oldest > 0 else ev.idle
	if randf() >= ev.chance(wait) / maxi(int(pool[0]), 1):
		return false
	return trigger().is_empty()


## Déclenche l'épreuve commune (la chance a parlé, ou la console) : la nôtre, puis l'ordre au groupe ; renvoie ce qui
## l'en empêche, ou "" (rien n'est envoyé si la nôtre ne peut pas commencer).
func trigger() -> String:
	var ks := range(Trials.KINDS.size())
	var keys := {}  # mélange pondéré : la première que chacun peut tirer l'est selon son poids (Economy.trial_weight)
	for k in ks:
		keys[k] = pow(randf(), 1.0 / Economy.trial_weight(Trials.KINDS[k]))
	ks.sort_custom(func(a: int, b: int) -> bool: return keys[a] > keys[b])
	var i := ks.find(Trials.KINDS.find(ev.last))
	if i >= 0:
		ks.append(ks.pop_at(i))  # jamais deux fois la même d'affilée, si l'on a le choix
	var order := PackedByteArray(ks)
	var err := ev.start(ev.pick(order), Economy.trial_level(ev.w.level_floor), 0, shared(order))
	if not err.is_empty():
		return err
	var bytes := Wire.trial(order)
	for id in Net.members():
		Net.send(id, bytes, true)
	_publish(true)
	return ""


func _on_message(from: int, kind: int, bytes: PackedByteArray) -> void:
	if kind != Wire.TRIAL or not active():
		return
	var order := Wire.read_trial(bytes)
	if order.size() != Trials.KINDS.size() or waiting() or is_instance_valid(ev.current) \
			or NetPeople.trial_mark(from) == 0 or ev.since_last() < _gap() or not _concerned():
		return
	if ev.eligible():
		ev.idle = 0.0  # notre part de l'épreuve commune, même si elle attend notre sortie de l'ascenseur
		_publish(true)
	_order = order
	_phase = GameState.phase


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
	if not ev.eligible():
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
