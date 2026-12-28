class_name TrialBots
extends RefCounted
## Faux participants d'une épreuve commune lancée seul par la console (trial group hors groupe) : pour tester le
## classement (BoardRanking) et les statistiques du groupe (GroupStats) sans second joueur. Noms des salles voisines
## (rivals.names, repris avec un numéro au-delà), un identifiant fixe par nom (ses statistiques se cumulent d'un test à
## l'autre) ; au moins un gagnant
## et un perdant, résultats tirés dans les bornes de l'épreuve à ce niveau (TrialScore les lit comme les vrais).

const FIRST := -2  ## identifiant du premier nom ; les suivants en dessous (SELF = -1, TEST = 0)
const MAX := 5  ## faux participants au plus, sans nombre demandé


## Identifiant d'un faux participant.
static func has(id: int) -> bool:
	return id <= FIRST


## n faux participants tirés au hasard (le groupe entier au plus) : [{id, name, won}], le premier gagnant, le second
## perdant. Noms épuisés : repris, suivis de leur tour (« Nom 2 »).
static func pick(n: int) -> Array:
	var names: Array = Economy.data.rivals.names
	var ids := range(names.size())
	ids.shuffle()
	var out := []
	for i in mini(n, Seating.MAX - 1):
		var lap := floori(i / float(names.size()))
		var k: int = ids[i % names.size()]
		var who := str(names[k]) + (" %d" % (lap + 1) if lap > 0 else "")
		out.append({"id": FIRST - (lap * names.size() + k), "name": who, "won": i == 0 or (i > 1 and randf() < 0.5)})
	return out


## Résultat cohérent (RoomTrial.result : x, le principal ; y, le départage) pour kind au niveau level.
static func score(kind: String, level: int, won: bool) -> Vector2:
	var v := func(key: String) -> float: return Economy.trial_value(kind, key, level)
	var part := func(lo: float, hi: float) -> float: return randf_range(lo, hi)
	match kind:
		"moves":
			return Vector2(v.call("rounds") * v.call("time") * part.call(0.4, 0.8), 0.0) if won \
				else Vector2(randi_range(0, int(v.call("rounds")) - 1), randi_range(0, int(v.call("count")) - 1))
		"lasers":
			return Vector2(randi_range(1, int(v.call("lives"))), 0.0) if won \
				else Vector2(v.call("time") * part.call(0.15, 0.95), 0.0)
		"colors":
			var react: float = v.call("time") * part.call(0.25, 0.75)
			return Vector2(react, 0.0) if won else Vector2(randi_range(0, int(v.call("rounds")) - 1), react)
		"pressure":
			return Vector2(v.call("react") * part.call(0.8, 3.0) * v.call("rounds"), 0.0) if won \
				else Vector2(randi_range(0, int(v.call("rounds")) - 1), part.call(0.5, v.call("away")))
		"targets", "sort":
			return Vector2(v.call("time") * part.call(0.4, 0.95), 0.0) if won \
				else Vector2(randi_range(0, int(v.call("count")) - 1), 0.0)
		"fill":
			return Vector2(v.call("time") * part.call(0.4, 0.95), 0.0) if won else Vector2(part.call(10.0, 95.0), 0.0)
		"gas":
			return Vector2(v.call("fill") * part.call(0.4, 0.9), 0.0) if won \
				else Vector2(randi_range(0, int(v.call("valves")) - 1), 0.0)
		"stealth":
			return Vector2(v.call("time") * part.call(0.4, 0.9), randi_range(1, int(v.call("lives")))) if won \
				else Vector2(randi_range(0, int(v.call("blocks")) - 1), randi_range(0, int(v.call("lives"))))
		"freeze":
			return Vector2(v.call("time") * part.call(0.4, 0.9), randi_range(1, int(v.call("lives")))) if won \
				else Vector2(part.call(1.0, 15.0), randi_range(0, int(v.call("lives"))))
		"flight":
			var hoops: float = v.call("count")
			return Vector2(hoops * part.call(2.0, 4.0), 0.0) if won else Vector2(randi_range(0, int(hoops) - 1), 0.0)
		"cube":  # réglages par manche : [niveau][manche]
			var row: Dictionary = Economy.data.trials.cube
			var time := 0.0
			var blocks := 0
			for t in row.time[clampi(level, 1, 3) - 1]:
				time += float(t)
			for c in row.count[clampi(level, 1, 3) - 1]:
				blocks += int(c)
			return Vector2(time * part.call(0.4, 0.9), 0.0) if won else Vector2(randi_range(0, blocks - 1), 0.0)
		"anomaly":
			return Vector2(v.call("time") * part.call(0.2, 0.9), 0.0) if won \
				else Vector2(randi_range(0, int(v.call("count")) - 1), 0.0)
		"echo":  # pas de durée réglée : une minute à peu près ; raté, de 0 à 3 étapes réussies
			return Vector2(part.call(40.0, 90.0), 0.0) if won else Vector2(randi_range(0, 3), 0.0)
	# TrialScore.DEFAULT : le temps tenu (pluie, dino, inondation)
	var held: float = v.call("time") if Economy.data.trials.get(kind, {}).has("time") else 60.0
	return Vector2(held, 0.0) if won else Vector2(held * part.call(0.15, 0.95), 0.0)
