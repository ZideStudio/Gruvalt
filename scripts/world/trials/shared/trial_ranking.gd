class_name TrialRanking
extends Node
## Classement d'une épreuve commune synchrone (RoomTrial, repère share.key) : ses participants, vus à leurs poses
## (Pose.trial, même repère) pendant l'épreuve ou à leur résultat (Wire.RANK : chacun envoie le sien à tout le groupe à
## sa fin, en fiable), et le nôtre (SELF). Parti (départ du groupe, ou le nôtre) ou muet depuis trials.rank_lost s (jeu
## figé, exclusion, sourdine) : « déconnecté », jamais attendu, repris s'il revient (pose ou résultat). Le classement
## (BoardRanking) dure trials.rank_show s une fois que tous ont fini, au plus trials.rank_wait s, ou jusqu'à ce que le
## joueur passe. Avec l'hologramme de test (console holo) : une ligne de plus, qui finit comme nous, Holograms.ECHO s
## après. Pur affichage : rien n'y touche la partie.

signal changed  ## une ligne a changé : BoardRanking la repeint

const SELF := -1  ## notre ligne (notre identifiant change si l'on quitte le groupe)
const TEST := 0  ## ligne de l'hologramme de test

var key := 0
var kind := ""
var rows := {}  ## id -> {name, tint, won, score, stake, done, gone, heard (ms)}
var skipped := false
var waited := 0.0  ## s passées au classement
var calm := 0.0  ## s depuis que tous ont fini ou sont partis
var _pose := Pose.new()


func setup(trial_key: int, trial_kind: String, test: Hologram) -> void:
	key = trial_key & TrialSync.KEY
	kind = trial_kind
	if is_instance_valid(test):
		rows[TEST] = _row(TEST)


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
		var bytes := WireRank.rank(key, won, score, stake)
		for id in Net.members():
			if id != Net.me():
				Net.send(id, bytes, true)
	if rows.has(TEST):
		get_tree().create_timer(Holograms.ECHO).timeout.connect(_echo.bind(won, score, stake))
	changed.emit()


## Les autres participants (sans nous).
func others() -> int:
	return rows.size() - int(rows.has(SELF))


## Participants pas encore finis ni partis.
func waiting() -> int:
	return rows.values().filter(func(r: Dictionary) -> bool: return not r.done and not r.gone).size()


## Une image du classement : les muets passent pour partis ; décompte une fois tous finis.
func step(delta: float) -> void:
	waited += delta
	var now := Time.get_ticks_msec()
	var lost := float(Economy.data.trials.rank_lost) * 1000.0
	for id in rows:
		var r: Dictionary = rows[id]
		if id != SELF and id != TEST and not r.done and not r.gone and now - int(r.heard) > lost:
			r.gone = true
			changed.emit()
	calm = calm + delta if waiting() == 0 else 0.0


## Secondes avant la fin, une fois tous finis.
func left() -> float:
	return float(Economy.data.trials.rank_show) - calm


func over() -> bool:
	return skipped or left() <= 0.0 or waited >= float(Economy.data.trials.rank_wait)


## Lignes dans l'ordre : [id, place] ; les finis classés (égalité : même place), puis ceux qui jouent encore, puis les
## partis (place 0).
func standings() -> Array:
	var done := rows.keys().filter(func(id: int) -> bool: return rows[id].done)
	done.sort_custom(func(a: int, b: int) -> bool: return TrialScore.compare(kind, rows[a], rows[b]) > 0)
	var out := []
	var place := 0
	for i in done.size():
		if i == 0 or TrialScore.compare(kind, rows[done[i - 1]], rows[done[i]]) != 0:
			place = i + 1
		out.append([done[i], place])
	for gone in [false, true]:
		for id in rows:
			if not rows[id].done and rows[id].gone == gone:
				out.append([id, 0])
	return out


## Fin du classement : notre place, ceux qui ont fini devant et derrière nous, et tous ceux qui l'ont jouée avec nous,
## dans les statistiques du groupe (GroupStats). L'hologramme de test n'y compte pas.
func record() -> void:
	if not rows.has(SELF):
		return
	var list := standings()
	var mine := 0
	for s in list:
		if s[0] == SELF:
			mine = s[1]
	var ahead := []
	var behind := []
	var with := {}
	for s in list:
		var id: int = s[0]
		if id == SELF or id == TEST:
			continue
		with[id] = rows[id].name
		if rows[id].done and s[1] != mine:
			(ahead if s[1] < mine else behind).append(id)
	GameState.journal.group.trial(kind, mine, rows[SELF].won, ahead, behind, with)


func _on_message(id: int, k: int, bytes: PackedByteArray) -> void:
	if k == Wire.POSE:
		if Wire.read_pose(bytes, _pose) and _pose.trial & TrialSync.KEY == key:
			_heard(id)
	elif k == Wire.RANK:
		var r := WireRank.read_rank(bytes)
		if not r.is_empty() and r.key == key:
			_heard(id).merge({"won": r.won, "score": r.score, "stake": r.stake, "done": true}, true)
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


func _leave(id: int) -> void:
	if rows.has(id) and id != SELF and id != TEST and not rows[id].done and not rows[id].gone:
		rows[id].gone = true
		changed.emit()


## Ligne neuve : pseudo (passé par SafeText ; sinon son n° de prisonnier) et teinte de son hologramme, gardés s'il part.
func _row(id: int) -> Dictionary:
	var who := Net.me() if id == SELF else id
	var n := Net.my_name() if id == SELF or id == TEST else Net.name_of(id)
	if n.is_empty() or n == "?":
		n = str(GameState.prisoner if id == SELF or id == TEST else int(Net.info(id).get("n", 0)))
	var tint := NetColors.of(who)
	return {"name": n, "tint": tint, "won": false, "score": Vector2.ZERO, "stake": 0.0, "done": false, "gone": false,
		"heard": Time.get_ticks_msec()}
