class_name TrialRanking
extends Node
## Classement d'une épreuve commune synchrone (RoomTrial, repère share.key) : ses participants, tous niveaux (un tableau
## par niveau, tables), vus à leurs poses (Pose.trial, même épreuve) pendant l'épreuve ou à leur résultat (Wire.RANK :
## chacun envoie le sien à tout le groupe à sa fin, en fiable), et le nôtre (SELF). Parti (départ du groupe, ou le nôtre) ou muet depuis trials.rank_lost s (jeu
## figé, exclusion, sourdine) : « déconnecté », jamais attendu, repris s'il revient (pose ou résultat). Le classement
## (BoardRanking) dure trials.rank_show s une fois que tous ont fini, au plus trials.rank_wait s, ou jusqu'à ce que le
## joueur passe. Avec l'hologramme de test (console holo) : une ligne de plus, qui finit comme nous, Holograms.ECHO s
## après. Faux participants de la console (TrialBots, trial group seul) : finissent peu après nous, à un niveau tiré
## (de 1 au nôtre), résultats tirés.
## Pur affichage : rien n'y touche la partie.

signal changed  ## une ligne a changé : BoardRanking la repeint

const SELF := -1  ## notre ligne (notre identifiant change si l'on quitte le groupe)
const TEST := 0  ## ligne de l'hologramme de test

var key := 0  ## repère du classement (TrialSync.rank_key : sans niveau, tous les niveaux de l'épreuve)
var sent := 0  ## notre repère, niveau compris, envoyé avec notre résultat
var level := 0  ## notre niveau
var kind := ""
var rows := {}  ## id -> {name, tint, won, score, stake, done, gone, heard (ms)}
var skipped := false
var waited := 0.0  ## s passées au classement
var calm := 0.0  ## s depuis que tous ont fini ou sont partis
var _pose := Pose.new()
var _bots := {}  ## id -> gagnant (TrialBots)


func setup(trial_key: int, trial_kind: String, test: Hologram, bots := 0) -> void:
	sent = trial_key & TrialSync.KEY
	key = TrialSync.rank_key(sent)
	level = TrialSync.level_of(sent)
	kind = trial_kind
	if is_instance_valid(test):
		rows[TEST] = _row(TEST)
	for b in TrialBots.pick(bots):
		rows[b.id] = _row(b.id)
		rows[b.id].merge({"name": b.name, "tint": NetColors.color(_bots.size() + 1), "level": randi_range(1, maxi(level, 1))}, true)  # niveaux mêlés : les tableaux du dessous
		_bots[b.id] = b.won


func _ready() -> void:
	Net.received.connect(_on_message)
	Net.departed.connect(_leave)
	Net.group_changed.connect(_on_group)


## Notre résultat et notre gain (ou perte), envoyés à tout le groupe ; ceux de l'hologramme de test suivent,
## Holograms.ECHO s plus tard.
func mine(won: bool, score: Vector2, stake: float) -> void:
	rows[SELF] = _row(SELF)
	rows[SELF].merge({"won": won, "score": score, "stake": stake, "done": true}, true)
	if Net.in_group():
		var bytes := WireRank.rank(sent, won, score, stake)
		for id in Net.members():
			if id != Net.me():
				Net.send(id, bytes, true)
	if rows.has(TEST):
		get_tree().create_timer(Holograms.ECHO).timeout.connect(_echo.bind(won, score, stake))
	for id in _bots:
		get_tree().create_timer(randf_range(0.3, 5.0)).timeout.connect(_bot.bind(id))
	changed.emit()


## Faux participant de la console (TrialBots) : il n'a pas de pose.
func is_bot(id: int) -> bool:
	return _bots.has(id)


## Les autres participants (sans nous).
func others() -> int:
	return rows.size() - int(rows.has(SELF))


## Un participant (pas parti) a besoin des règles (Pose.rules) : elles s'affichent pour tous, même durée partout.
func needs_rules() -> bool:
	return rows.values().any(func(r: Dictionary) -> bool: return r.rules and not r.gone)


## Participants attendus, pas encore finis ni partis : seulement ceux qu'on voit en hologramme (même niveau, hors
## TrialSync.UNSEEN) ; les autres (autres niveaux : tableaux du dessous) arrivent s'ils finissent à temps.
func waiting() -> int:
	return rows.values().filter(func(r: Dictionary) -> bool: return not r.done and not r.gone and awaited(r)).size()


func awaited(r: Dictionary) -> bool:
	return int(r.level) == level and not kind in TrialSync.UNSEEN


## Une image du classement : les muets passent pour partis ; décompte une fois tous finis.
func step(delta: float) -> void:
	waited += delta
	var now := Time.get_ticks_msec()
	var lost := float(Economy.data.trials.rank_lost) * 1000.0
	for id in rows:
		var r: Dictionary = rows[id]
		if id != SELF and id != TEST and not _bots.has(id) and not r.done and not r.gone and now - int(r.heard) > lost:
			r.gone = true
			changed.emit()
	calm = calm + delta if waiting() == 0 else 0.0


## Secondes avant la fin, une fois tous finis.
func left() -> float:
	return float(Economy.data.trials.rank_show) - calm


func over() -> bool:
	return skipped or left() <= 0.0 or waited >= float(Economy.data.trials.rank_wait)


## Un tableau par niveau, du plus haut au plus bas (« Classement des débutants » ensuite) : [[niveau, lignes]…].
func tables() -> Array:
	var levels := {}
	for id in rows:
		levels[level_of(id)] = true
	var order := levels.keys()
	order.sort()
	order.reverse()
	return order.map(func(lv: int) -> Array:
		return [lv, _standings(rows.keys().filter(func(id: int) -> bool: return level_of(id) == lv))])


## Niveau d'une ligne (pose ou résultat) ; pas encore connu : le nôtre.
func level_of(id: int) -> int:
	var lv := int(rows[id].level)
	return lv if lv > 0 else level


## Classement figé pour la carrière (TrialHistory) : une ligne par participant, tableaux dans l'ordre.
func snapshot() -> Array:
	var out := []
	for t in tables():
		for s in t[1]:
			var r: Dictionary = rows[s[0]]
			out.append({"n": r.name, "c": r.tint.to_html(false), "l": t[0], "w": r.won, "s": [r.score.x, r.score.y],
				"m": r.stake, "p": s[1], "e": 0 if r.done else (2 if r.gone else 1), "me": s[0] == SELF})
	return out


## Gagnants à faire briller (Holograms) : la 1re place du premier tableau, égalités comprises, sans nous.
func stars() -> Array:
	var t := tables()
	if t.is_empty():
		return []
	return t[0][1].filter(func(s: Array) -> bool: return s[1] == 1 and s[0] != SELF).map(func(s: Array) -> int: return s[0])


## Lignes d'un tableau dans l'ordre : [id, place] ; les finis classés (égalité : même place ; seul dans son tableau :
## place 0, ni médaille ni statistiques), puis ceux qui jouent encore, puis les partis (place 0).
func _standings(ids: Array) -> Array:
	var done := ids.filter(func(id: int) -> bool: return rows[id].done)
	done.sort_custom(func(a: int, b: int) -> bool: return TrialScore.compare(kind, rows[a], rows[b]) > 0)
	var out := []
	var place := 0
	for i in done.size():
		if i == 0 or TrialScore.compare(kind, rows[done[i - 1]], rows[done[i]]) != 0:
			place = i + 1
		out.append([done[i], place if ids.size() > 1 else 0])
	for gone in [false, true]:
		for id in ids:
			if not rows[id].done and rows[id].gone == gone:
				out.append([id, 0])
	return out


## Fin du classement : notre place dans notre tableau, ceux qui y ont fini devant et derrière nous, et tous ceux qui
## ont joué l'épreuve avec nous (tous niveaux), dans les statistiques du groupe (GroupStats) ; missions du groupe
## (épreuves communes, médailles d'or, podiums). L'hologramme de test n'y compte pas.
func record() -> void:
	if not rows.has(SELF):
		return
	var mine := 0
	var table := []
	for t in tables():
		for s in t[1]:
			if s[0] == SELF:
				mine = s[1]
				table = t[1]
	var ahead := []
	var behind := []
	var with := {}
	for id in rows:
		if id != SELF and id != TEST:
			with[id] = rows[id].name
	for s in table:
		var id: int = s[0]
		if id != SELF and id != TEST and rows[id].done and mine > 0 and s[1] != mine:
			(ahead if s[1] < mine else behind).append(id)
	var j := GameState.journal
	j.group.trial(kind, mine, rows[SELF].won, ahead, behind, with)
	if GameState.available("missions"):
		Missions.open_feats(j)  # la première épreuve commune ouvre celles du groupe : elle y compte déjà
	j.record("group_trial", kind)
	if mine == 1:
		j.record("gold", kind)
	if mine >= 1 and mine <= 3:
		j.record("podium", kind)


func _on_message(id: int, k: int, bytes: PackedByteArray) -> void:
	if k == Wire.POSE:
		if Wire.read_pose(bytes, _pose) and _pose.trial & TrialSync.KEY != 0 and TrialSync.rank_key(_pose.trial) == key:
			var r := _heard(id)
			r.level = TrialSync.level_of(_pose.trial)
			r.rules = r.rules or _pose.rules
	elif k == Wire.RANK:
		var r := WireRank.read_rank(bytes)
		if not r.is_empty() and r.key != 0 and TrialSync.rank_key(r.key) == key:
			_heard(id).merge({"won": r.won, "score": r.score, "stake": r.stake, "done": true, "level": TrialSync.level_of(r.key)}, true)
			changed.emit()


## Un participant vient de se manifester : sa ligne, créée au besoin, plus « déconnecté ».
func _heard(id: int) -> Dictionary:
	if not rows.has(id):
		rows[id] = _row(id)
		changed.emit()
	var r: Dictionary = rows[id]
	r.heard = Time.get_ticks_msec()
	if r.gone:
		r.gone = false
		changed.emit()
	return r


## Hors du groupe (le nôtre compris) : ceux qui jouaient encore passent pour partis.
func _on_group() -> void:
	if not Net.in_group():
		for id in rows.keys():
			_leave(id)


## L'hologramme de test finit comme nous, Holograms.ECHO s plus tard.
func _echo(won: bool, score: Vector2, stake: float) -> void:
	rows[TEST].merge({"won": won, "score": score, "stake": stake, "done": true}, true)
	changed.emit()


## Un faux participant finit : résultat tiré (TrialBots.score), gain ou perte à l'échelle des nôtres.
func _bot(id: int) -> void:
	var won: bool = _bots[id]
	var stake := TrialScore.stake(won) * (1.0 if won else randf_range(0.2, 1.5))
	rows[id].merge({"won": won, "score": TrialBots.score(kind, level_of(id), won), "stake": stake, "done": true}, true)
	changed.emit()


func _leave(id: int) -> void:
	if rows.has(id) and id != SELF and id != TEST and not _bots.has(id) and not rows[id].done and not rows[id].gone:
		rows[id].gone = true
		changed.emit()


## Ligne neuve : pseudo (passé par SafeText ; sinon son n° de prisonnier) et teinte de son hologramme, gardés s'il part.
func _row(id: int) -> Dictionary:
	var who := Net.me() if id == SELF else id
	var n := Net.my_name() if id == SELF or id == TEST else Net.name_of(id)
	if n.is_empty() or n == "?":
		n = str(GameState.prisoner if id == SELF or id == TEST else int(Net.info(id).get("n", 0)))
	var tint := NetColors.of(who)
	return {"name": n, "tint": tint, "level": level if id == SELF or id == TEST else 0, "won": false, "score": Vector2.ZERO, "stake": 0.0, "done": false, "gone": false,
		"heard": Time.get_ticks_msec(), "rules": false}
