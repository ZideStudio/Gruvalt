class_name GroupStats
extends RefCounted
## Statistiques multijoueur de la partie (Registre › Statistiques › Multijoueur), sauvegardées avec le carnet
## (Journal.group) : affichage seul, rien n'y touche la partie. Relevées par GroupWatch (temps, blocs et argent du
## groupe), les hologrammes (coups de pioche entendus, emotes vues), Emotes (les nôtres) et TrialRanking (épreuves
## communes). Les autres joueurs par identifiant Steam : PEOPLE au plus, le moins côtoyé laisse sa place.

const PEOPLE := 50
const NAME := 32  ## caractères d'un pseudo gardé

## Clés des totaux : temps en groupe (s), blocs cassés et argent gagné par le groupe (nous compris), coups de pioche
## entendus, emotes faites et vues, épreuves communes jouées, gagnées, premières places, podiums, places additionnées
## et épreuves classées (place moyenne), deuxièmes et troisièmes places (médailles d'argent et de bronze ; l'or :
## first).
const KEYS := ["time", "blocks", "money", "hits", "emotes", "seen", "trials", "won", "first", "podium", "places", "ranked",
	"second", "third"]

var totals := {}  ## clé de KEYS -> quantité
## id Steam (texte) -> {n : pseudo, t : s ensemble, c : épreuves communes ensemble, w : fini devant lui, l : fini
## derrière lui, d : dernière fois ensemble (unix)}
var people := {}
var best := {}  ## épreuve -> meilleure place


func add(key: String, n := 1.0) -> void:
	totals[key] = float(totals.get(key, 0.0)) + n


func total(key: String) -> float:
	return float(totals.get(key, 0.0))


## Un membre du groupe, dt s de plus avec nous.
func meet(id: String, name: String, dt: float) -> void:
	var p := _person(id, name)
	p.t += dt
	p.d = Time.get_unix_time_from_system()


## Fin d'une épreuve commune : notre place (0 : aucune), gagnée ou non ; with : ceux qui l'ont jouée avec nous (id ->
## pseudo), dont ceux qui ont fini devant (ahead) et derrière (behind) nous.
func trial(kind: String, place: int, won: bool, ahead: Array, behind: Array, with: Dictionary) -> void:
	add("trials")
	if won:
		add("won")
	if place > 0:
		add("places", place)
		add("ranked")
		if place <= 3:
			add(["first", "second", "third"][place - 1])
			add("podium")
		best[kind] = mini(int(best.get(kind, place)), place)
	for id in with:
		var p := _person(str(id), str(with[id]))
		p.c += 1
		p.d = Time.get_unix_time_from_system()
		if id in ahead:
			p.l += 1
		elif id in behind:
			p.w += 1


## Place moyenne aux épreuves communes classées, 0 sans aucune.
func average() -> float:
	return total("places") / total("ranked") if total("ranked") > 0.0 else 0.0


## L'id de celui qui a le plus souvent fini devant nous (field « l ») ou derrière nous (« w »), vide si personne.
func most(field: String) -> String:
	var out := ""
	for id in people:
		if int(people[id][field]) > 0 and (out.is_empty() or int(people[id][field]) > int(people[out][field])):
			out = id
	return out


## Les ids, du plus côtoyé au moins côtoyé.
func friends() -> Array:
	var ids := people.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return people[a].t > people[b].t)
	return ids


## Ajoute celles d'une autre sauvegarde (Registre, « Général » : SaveTotals) : totaux additionnés, joueurs réunis par
## id (pseudo de la dernière rencontre), meilleure place la plus haute ; affichage seul, sans plafond PEOPLE.
func merge(o: GroupStats) -> void:
	for k in o.totals:
		add(k, o.totals[k])
	for id in o.people:
		var q: Dictionary = o.people[id]
		if not people.has(id):
			people[id] = q.duplicate()
			continue
		var p: Dictionary = people[id]
		for f in ["t", "c", "w", "l"]:
			p[f] += q[f]
		if float(q.d) > float(p.d):
			p.d = q.d
			if not str(q.n).is_empty():
				p.n = q.n
	for k in o.best:
		best[k] = mini(int(best.get(k, o.best[k])), int(o.best[k]))


func _person(id: String, name: String) -> Dictionary:
	if not people.has(id):
		if people.size() >= PEOPLE:
			var least := ""
			for k in people:
				if least.is_empty() or people[k].t < people[least].t:
					least = k
			people.erase(least)
		people[id] = {"n": "", "t": 0.0, "c": 0, "w": 0, "l": 0, "d": 0.0}
	var p: Dictionary = people[id]
	if not name.is_empty() and name != "?":
		p.n = SafeText.clean(name, NAME)
	return p


func to_dict() -> Dictionary:
	return {"totals": totals, "people": people, "best": best}


## Relit des statistiques sauvegardées (JSON : les nombres reviennent en flottants) ; ce qui est mal formé est ignoré.
func from_dict(d: Dictionary) -> void:
	totals = {}
	people = {}
	best = {}
	var t = d.get("totals", {})
	if t is Dictionary:
		for k in KEYS:
			if t.has(k) and (t[k] is float or t[k] is int):
				totals[k] = maxf(float(t[k]), 0.0)
	var ps = d.get("people", {})
	if ps is Dictionary:
		for id in ps:
			var p = ps[id]
			if people.size() < PEOPLE and p is Dictionary and str(id).is_valid_int():
				people[str(id)] = {"n": SafeText.clean(str(p.get("n", "")), NAME), "t": float(p.get("t", 0.0)),
					"c": int(p.get("c", 0)), "w": int(p.get("w", 0)), "l": int(p.get("l", 0)), "d": float(p.get("d", 0.0))}
	var b = d.get("best", {})
	if b is Dictionary:
		for k in b:
			if str(k).is_valid_ascii_identifier() and str(k).length() <= 16:  # un type d'épreuve (Trials.KINDS)
				best[str(k)] = maxi(int(b[k]), 1)
