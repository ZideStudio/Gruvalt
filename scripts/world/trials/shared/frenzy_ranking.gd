class_name FrenzyRanking
extends RefCounted
## Classement d'une frénésie commune (TrialFrenzy) : tous ceux qui l'ont eue à notre niveau, sur ses épreuves jouées
## jusqu'ici. D'abord le nombre de réussies, puis la somme des places à chacune (parmi eux ; pas finie : la dernière).
## Rien de plus sur le réseau : il relit les lignes de chaque épreuve (TrialRanking.rows, celle en cours comprise). La
## première est commune à d'autres, qui n'ont pas la frénésie : ses participants sont ceux vus aux suivantes.

var count := 0
var _rounds := []  ## par épreuve : [type, lignes (id -> ligne)]
var _sums := {}  ## id -> {wins, places, stake}, du dernier calcul (standings)


func _init(n: int) -> void:
	count = n


func add(r: TrialRanking) -> void:
	_rounds.append([r.kind, r.rows])


func title(on: Node) -> String:
	var t := on.tr("TRIAL_FRENZY")
	return t if _rounds.size() >= count else "%s %d/%d" % [t, _rounds.size(), count]


## Lignes dans l'ordre : [id, place] (TrialScore.standings).
func standings(level: int) -> Array:
	var ids := _ids(level)
	_sums = {}
	for id in ids:
		_sums[id] = {"wins": 0, "places": 0, "stake": 0.0}
	for r in _rounds:
		_count(r[0], r[1], ids)
	return TrialScore.standings(ids, line, _ahead)


## id est de cette frénésie, à notre niveau.
func has(id: int, level: int) -> bool:
	return id in _ids(level)


## Ligne d'un participant (RankingLine) : réussies et gain total ; parti avant l'épreuve en cours : « déconnecté ».
func line(id: int) -> Dictionary:
	var now: Dictionary = _rounds.back()[1]
	var row := {}
	for r in _rounds:
		row = r[1].get(id, row)
	var s: Dictionary = _sums.get(id, {"wins": 0, "stake": 0.0})
	return row.merged({"won": s.wins > 0, "stake": s.stake, "done": row.done and now.has(id), "gone": row.gone or not now.has(id),
		"text": TranslationServer.translate("RANK_FRENZY") % [s.wins, count]}, true)


func _ids(level: int) -> Array:
	var ids := {}
	for r in _rounds.slice(1):
		if r[0] == "echo" and not ids.is_empty():  # son niveau est celui du morceau, propre à chacun
			continue
		for id in r[1]:
			if id == TrialRanking.SELF or int(r[1][id].level) == level:
				ids[id] = true
	return ids.keys()


func _count(kind: String, rows: Dictionary, ids: Array) -> void:
	var done := ids.filter(func(id: int) -> bool: return rows.has(id) and rows[id].done)
	done.sort_custom(func(a: int, b: int) -> bool: return TrialScore.compare(kind, rows[a], rows[b]) > 0)
	var place := 0
	for i in done.size():
		var id: int = done[i]
		if i == 0 or TrialScore.compare(kind, rows[done[i - 1]], rows[id]) != 0:
			place = i + 1
		_sums[id].wins += int(rows[id].won)
		_sums[id].places += place
		_sums[id].stake += float(rows[id].stake)
	for id in ids:
		if not id in done:
			_sums[id].places += ids.size()


## 1 : a devant b ; -1 : b devant ; 0 : égalité.
func _ahead(a: int, b: int) -> int:
	if _sums[a].wins != _sums[b].wins:
		return 1 if _sums[a].wins > _sums[b].wins else -1
	return signi(_sums[b].places - _sums[a].places)
