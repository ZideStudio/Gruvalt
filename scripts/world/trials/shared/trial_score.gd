class_name TrialScore
extends RefCounted
## Notation des épreuves communes (classement de fin, TrialRanking) : chaque épreuve rend son résultat (RoomTrial.result :
## x, le principal ; y, le départage) et cette table dit comment le lire et l'écrire. Gagné passe avant perdu ; puis x,
## puis y, chacun dans son sens (1 : plus c'est mieux ; -1 : moins c'est mieux ; 0 : ignoré). Égalité : même rang.

## épreuve -> [gagné, perdu], chacun [format de x, sens de x, sens de y] ; sans entrée : DEFAULT, le temps tenu.
const NOTES := {
	"moves": [["time", -1, 0], ["sets", 1, 1]],  # temps pour tout refaire ; sinon suites, puis mouvements de la suivante
	"dino": [["time", 1, 0], ["time", 1, 0]],
	"lasers": [["lives", 1, 0], ["time", 1, 0]],  # vies gardées ; sinon temps tenu
	"colors": [["react", -1, 0], ["rounds", 1, -1]],  # temps moyen pour valider ; sinon manches, puis ce temps
	"pressure": [["time", -1, 0], ["rounds", 1, -1]],  # temps jusqu'à la dernière plaque ; sinon plaques, puis distance
	"targets": [["time", -1, 0], ["targets", 1, 0]],
	"fill": [["time", -1, 0], ["share", 1, 0]],  # temps pour déposer sa part ; sinon pourcentage déposé
	"gas": [["time", -1, 0], ["valves", 1, 0]],
	"stealth": [["time", -1, 1], ["blocks", 1, 1]],  # puis les vies gardées
	"flight": [["time", -1, 0], ["hoops", 1, 0]],  # temps de vol ; sinon cerceaux traversés
	"freeze": [["time", -1, 1], ["dist", -1, 1]],  # temps jusqu'à la ligne ; sinon distance qui restait ; puis les vies
	"sort": [["time", -1, 0], ["sorted", 1, 0]],  # temps pour tout trier ; sinon pépites bien triées
	"cube": [["time", -1, 0], ["blocks", 1, 0]],  # temps pour tout reproduire ; sinon bons blocs cassés
	"anomaly": [["time", -1, 0], ["found", 1, 0]],  # temps de recherche ; sinon anomalies trouvées
	"echo": [["time", -1, 0], ["stages", 1, 0]],  # temps jusqu'à la dernière note ; sinon étapes réussies
}
const DEFAULT := [["time", 1, 0], ["time", 1, 0]]  # temps tenu (pluie : égalité entre ceux qui ont tenu)
const FORMATS := {"time": "RANK_TIME", "react": "RANK_REACT", "dist": "RANK_DIST", "lives": "RANK_LIVES",
	"sets": "RANK_SETS", "rounds": "RANK_ROUNDS", "targets": "RANK_TARGETS", "share": "RANK_SHARE",
	"valves": "RANK_VALVES", "blocks": "RANK_BLOCKS", "hoops": "RANK_HOOPS", "sorted": "RANK_SORTED",
	"found": "RANK_FOUND", "stages": "RANK_STAGES"}
const DECIMALS := ["time", "react", "dist"]  # écrits au dixième ; les autres en entier
const EPS := 0.05  ## écart sous lequel deux valeurs sont égales (le dixième de seconde affiché)


## Rang relatif de deux résultats ({won, score}) : 1, a devant ; -1, b devant ; 0, égalité.
static func compare(kind: String, a: Dictionary, b: Dictionary) -> int:
	if a.won != b.won:
		return 1 if a.won else -1
	var n := _note(kind, a.won)
	var d := _sign(a.score.x - b.score.x) * int(n[1])
	return d if d != 0 else _sign(a.score.y - b.score.y) * int(n[2])


## Le résultat écrit pour le classement (« 12,4 s », « Vies : 2 », « Suites : 3 »).
static func text(kind: String, won: bool, score: Vector2) -> String:
	var f: String = _note(kind, won)[0]
	var key: String = FORMATS.get(f, "RANK_TIME")
	if f in DECIMALS:
		var s := "%.1f" % maxf(score.x, 0.0)
		return TranslationServer.translate(key) % s.replace(".", TranslationServer.translate("DECIMAL_SEP"))
	return TranslationServer.translate(key) % int(score.x)


## Lignes d'un tableau dans l'ordre : [id, place] ; les finis classés par ahead(a, b) (1 : a devant ; 0 : égalité, même
## place ; seul dans son tableau : place 0, ni médaille ni statistiques), puis ceux qui jouent encore, puis les partis
## (place 0). line(id) : {done, gone}.
static func standings(ids: Array, line: Callable, ahead: Callable) -> Array:
	var done := ids.filter(func(id: int) -> bool: return line.call(id).done)
	done.sort_custom(func(a: int, b: int) -> bool: return ahead.call(a, b) > 0)
	var out := []
	var place := 0
	for i in done.size():
		if i == 0 or ahead.call(done[i - 1], done[i]) != 0:
			place = i + 1
		out.append([done[i], place if ids.size() > 1 else 0])
	for gone in [false, true]:
		for id in ids:
			var l: Dictionary = line.call(id)
			if not l.done and l.gone == gone:
				out.append([id, 0])
	return out


## Gain (positif) ou perte (négative) d'une épreuve de salle, versé à sa fin (RoomTrial._finish) : gagnée, reward_share
## du prix du prochain étage à débloquer, en compte rond ; perdue, 1 - lose_keep de l'argent s'en va ; des deux, seulement la
## part que paient les ventes (FloorPay.share) : les missions ne font grossir ni l'un ni l'autre. group (au moins un
## autre à la même épreuve) : gain + group_bonus, perte − group_relief.
static func stake(won: bool, group := false) -> float:
	var c: Dictionary = Economy.data.trials
	var f := Missions.home_floor()
	if won:
		var gain := Economy.round_down(FloorPay.sales(f) * float(c.reward_share))
		return floorf(gain * (1.0 + float(c.group_bonus))) if group else gain  # pas de round_down : il mangerait le bonus
	var loss := GameState.money * (float(c.lose_keep) - 1.0) * FloorPay.share(f)
	return loss * (1.0 - float(c.group_relief)) if group else loss


static func _note(kind: String, won: bool) -> Array:
	return NOTES.get(kind, DEFAULT)[0 if won else 1]


static func _sign(d: float) -> int:
	return 0 if absf(d) < EPS else (1 if d > 0.0 else -1)
