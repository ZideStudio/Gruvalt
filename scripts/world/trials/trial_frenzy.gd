class_name TrialFrenzy
extends RefCounted
## Frénésie de salle (Trials.frenzy) : une épreuve qui se déclenche a une chance (trials.frenzy : chance) d'en ouvrir
## count à la suite, toujours autant, chacune annoncée « ÉPREUVE 2/3 ! » (RoomTrial.rush), sans rendre la salle entre
## deux ; seulement pour qui a déjà vécu celle d'un boss (BossFrenzy ; carnet, FOUND), jamais en démo ni en bêta fermée
## (Edition.LOCKS). Jamais deux fois la même, l'Écho seulement en dernier (tiré en premier : pas de frénésie). Un échec ne
## coûte que sa part de la pénalité, le total s'anime une fois à la fin (TrialRoom.finish).
## Seul, les suivantes sont tirées parmi celles de l'étage. En épreuve commune (TrialSync), la chance vient de la graine :
## tous ceux qui l'ont débloquée l'ont ensemble ; les suivantes sont prises dans l'ordre déjà reçu, communes à ceux du
## même niveau, au même instant (TrialRanking.brief : on s'attend entre deux) ; classement à la fin sur les trois
## (FrenzyRanking).

const FOUND := "frenzy"  ## carnet : une frénésie de boss vécue
const SALT := 7919  ## le tirage de la frénésie ne suit pas celui de l'épreuve

var ev: Trials
var index := 0  ## épreuve en cours, à partir de 0
var count := 0  ## 0 : pas de frénésie
var wins := 0
var gain := 0.0  ## argent gagné ou perdu depuis le début
var _level := 1
var _exact := false  ## niveau imposé (console, épreuve commune) : jamais adouci (Trials.eased)
var _played := []
var _order := PackedByteArray()  ## ordre de l'épreuve commune, vide : seul
var _seed := -1
var _table: FrenzyRanking


func _init(trials: Trials) -> void:
	ev = trials


static func unlocked() -> bool:
	return not Edition.locked("frenzy") and (GameState.phase >= 3 or GameState.prestige > 0 or GameState.journal.found.has(FOUND))


static func cfg(key: String) -> float:
	return float(Economy.data.trials.frenzy[key])


## Notre épreuve seule vient de commencer, à la difficulté level de l'étage : peut-être la première d'une frénésie.
func roll(level: int) -> void:
	if unlocked() and randf() < cfg("chance"):
		open(level)


## Épreuve commune qui vient de commencer : le même tirage pour tous ; forced (console) : pour tous, débloquée ou non.
func roll_common(order: PackedByteArray, forced := false) -> void:
	var share := ev.current.share
	var r := RandomNumberGenerator.new()
	r.seed = share.common * 31 + SALT
	if not forced and (not unlocked() or r.randf() >= cfg("chance")):
		return
	if share.synced:
		open(ev.current.level, true, order, share.common)
	else:  # commencée en retard : la nôtre, seul
		open(ev.current.level if forced else Economy.trial_level(ev.w.level_floor), forced)


## Console : une frénésie sur-le-champ, à ce niveau ; renvoie ce qui l'en empêche, ou "".
func force(level: int) -> String:
	var kinds := Trials.playable(Economy.trial_kinds(ev.w.level_floor)).filter(func(k): return k != "echo")
	var err := ev.start(Trials.weighted(kinds), level)
	if err.is_empty():
		open(clampi(level, 1, 3), true)
	return err


## L'épreuve en cours est la première d'une frénésie.
func open(level: int, exact := false, order := PackedByteArray(), common := -1) -> void:
	if ev.current.kind == "echo":
		return
	index = 0
	count = int(cfg("count"))
	wins = 0
	gain = 0.0
	_level = level
	_exact = exact
	_order = order
	_seed = common
	_played = []
	_table = FrenzyRanking.new(count)
	_mark(ev.current)


## t est de cette frénésie, et une autre la suit.
func more(t: RoomTrial) -> bool:
	return ours(t) and index < count - 1


## t est de cette frénésie (celle d'un boss : BossFrenzy).
func ours(t: RoomTrial) -> bool:
	return t.rush.y > 0 and not t.boss


## Une épreuve finie, argent versé (TrialRoom.finish).
func paid(money: float, won: bool) -> void:
	gain += money
	wins += int(won)


## La suivante, dans la même image : pas de Trials.blocked (après « remplir », le joueur est près de la cabine).
func follow(before: RoomTrial) -> void:
	index += 1
	var kind := _pick()
	var common := (_seed * 31 + index * SALT) % 1000003 if _seed >= 0 else -1
	var t := ev.launch(kind, _level if _exact else Trials.eased(kind, _level), 0, common, _seed >= 0, Vector2i(index + 1, count))
	if t.ranking and before.ranking:
		t.ranking.invite(before.ranking.guests())
	_mark(t)


func _mark(t: RoomTrial) -> void:
	_played.append(t.kind)
	t.rush = Vector2i(index + 1, count)
	t.cost = 1.0 / count
	if t.ranking:
		_table.add(t.ranking)
		t.ranking.chain(_table if index > 0 else null, index < count - 1, t.cost)


func _pick() -> String:
	var last := index == count - 1
	var fits := func(k: String) -> bool: return not k in _played and (last or k != "echo")
	if not _order.is_empty():  # la première de l'ordre est déjà jouée ; cibles : tous n'ont pas l'aspistolet
		for k in line(_order).slice(1):
			if fits.call(k):
				return k
	var kinds := Trials.playable(Economy.trial_kinds(ev.w.level_floor))
	var fresh := kinds.filter(fits)
	return Trials.weighted(fresh if not fresh.is_empty() else kinds)


## Épreuves d'un ordre commun que tous peuvent jouer en frénésie, dans l'ordre : toutes déjà vues, sauf les cibles.
static func line(order: PackedByteArray) -> Array:
	var drawn := Economy.drawn_trials()
	return Array(order).map(func(k: int) -> String: return Trials.KINDS[k]).filter(func(k: String) -> bool:
		return k != "targets" and k in drawn)
