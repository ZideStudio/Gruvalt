class_name Journal
extends RefCounted
## Carnet de la partie, sauvegardé avec elle (GameState.journal) : ce que le terminal a déjà montré (notifications,
## TerminalNews), ce que le joueur a trouvé (pépites, épreuves, boss), ses missions (Missions), ses chiffres par
## étage (blocs cassés, temps passé) et ses totaux de partie (Registre › Prison › Général).

signal changed  ## trouvaille, mission ou étoile : le terminal et le grand écran se mettent à jour

var seen := {}  # clé de notification -> valeur déjà vue (une valeur plus haute la rallume : plafond relevé…)
var found := {}  # "ore:m" (dont "ore:red", "ore:golden"), "trial:kind", "boss", "missions:p:f" -> true
var missions: Array = []  # missions en cours ou à réclamer (Missions), contrats et faits d'armes
var feats := {}  # fait d'armes déjà réclamé -> true
var claimed: Array = []  # contrats réclamés depuis le dernier tirage (nouvel étage) : revus, estompés, en bas de la liste
var floors := {}  # "phase:étage" -> {"b": blocs cassés, "s": pépites vendues, "m": argent gagné, "t": secondes passées}
var totals := {}  # fait noté (record : « trial », « boss », « spin »…) -> quantité sur toute la partie
var next_id := 1  # numéro de la prochaine mission
var replay := ""  # morceau d'Écho raté sans avoir jamais été réussi : rejoué à la prochaine (PianoScore.pick)
var group := GroupStats.new()  # statistiques multijoueur (Registre › Statistiques › Multijoueur)
var legacy := false  # ancienne sauvegarde : ce qui existe déjà passe pour vu (TerminalNews.pending)
var _queued := false


func clear() -> void:
	seen = {}
	found = {}
	missions = []
	feats = {}
	claimed = []
	floors = {}
	totals = {}
	next_id = 1
	replay = ""
	group = GroupStats.new()
	legacy = false
	changed.emit()


func to_dict() -> Dictionary:
	return {"seen": seen, "found": found.keys(), "missions": missions, "feats": feats.keys(), "claimed": claimed, "floors": floors, "totals": totals, "next": next_id, "replay": replay, "group": group.to_dict()}


## Relit un carnet sauvegardé (JSON : les nombres reviennent en flottants).
func from_dict(d: Dictionary) -> void:
	clear()
	for k in d.get("seen", {}):
		seen[str(k)] = int(d.seen[k])
	for k in d.get("found", []):
		found[str(k)] = true
	for m in d.get("missions", []):
		if not (m is Dictionary and m.has("id") and m.has("kind")):
			continue
		if m.get("feat", false):  # mission globale : son id (celui de son genre, avant qu'elles en aient un)
			m["fid"] = str(m.get("fid", m.kind))
			if not Missions.cfg().feats.has(m.fid):
				continue  # retirée de balance.json
		if m.kind == "trials_all":  # le but suit les épreuves tirées (une retirée des tirages n'est plus exigée)
			m["goal"] = mini(int(m.get("goal", 1)), Economy.drawn_trials().size())
		missions.append(m)
	for k in d.get("feats", []):
		feats[str(k)] = true
	for m in d.get("claimed", []):
		if m is Dictionary and m.has("id") and m.has("kind") and m.has("paid"):
			claimed.append(m)
	for k in d.get("floors", {}):
		var s: Dictionary = d.floors[k]
		floors[str(k)] = {"b": int(s.get("b", 0)), "s": int(s.get("s", 0)), "m": float(s.get("m", 0.0)), "t": float(s.get("t", 0.0))}
	for k in d.get("totals", {}):
		totals[str(k)] = float(d.totals[k])
	next_id = int(d.get("next", 1))
	replay = str(d.get("replay", ""))
	var g = d.get("group", {})
	group.from_dict(g if g is Dictionary else {})
	changed.emit()


## Ancienne sauvegarde : ce qu'elle a forcément déjà croisé est trouvé (minerais des étages atteints, pépites des
## boss rencontrés) ; les notifications seront toutes vues à la première ouverture du terminal.
func adopt() -> void:
	legacy = true
	for m in Economy.materials_until(GameState.max_floor):
		found["ore:" + m] = true
	for p in range(1, GameState.phase + 1):
		Economy.within(p, func() -> void:
			for f in Economy.boss_floors():
				if p < GameState.phase or f >= GameState.max_floor:
					found["ore:red"] = true
					found["boss"] = true
					if Economy.data.get("single_red", false):
						found["ore:golden"] = true)


func find(key: String) -> void:
	if not found.has(key):
		found[key] = true
		record("found")
		changed.emit()


## Ce qui se passe en jeu, pour les missions (Missions.progress) : what (« break », « sell »…), son détail (minerai,
## épreuve…), sa quantité. Une seule mise à jour par image, même si tout bouge à la fois.
func record(what: String, detail := "", n := 1.0) -> void:
	totals[what] = float(totals.get(what, 0.0)) + (1.0 if what == "boss" else n)  # boss : n est la part du temps restant
	if Missions.progress(self, what, detail, n) and not _queued:
		_queued = true
		_emit.call_deferred()


func _emit() -> void:
	_queued = false
	changed.emit()


func has(key: String) -> bool:
	return found.has(key)


## Notification encore à voir : valeur courante au-dessus de la dernière vue.
func news(key: String, value := 1) -> bool:
	return value > int(seen.get(key, 0))


## Vu au terminal ; vrai si c'était nouveau.
func see(key: String, value := 1) -> bool:
	if not news(key, value):
		return false
	seen[key] = value
	return true


static func floor_key(p: int, f: int) -> String:
	return "%d:%d" % [p, f]


## Chiffres d'un étage (blocs cassés, pépites vendues, argent gagné, temps passé), à zéro s'il n'a pas été joué.
func floor_stats(p: int, f: int) -> Dictionary:
	return floors.get(floor_key(p, f), {"b": 0, "s": 0, "m": 0.0, "t": 0.0})


## Les chiffres de l'étage, créés au premier fait.
func _stats(p: int, f: int) -> Dictionary:
	var k := floor_key(p, f)
	if not floors.has(k):
		floors[k] = {"b": 0, "s": 0, "m": 0.0, "t": 0.0}
	return floors[k]


func count_block(p: int, f: int) -> void:
	_stats(p, f).b += 1


func count_sale(p: int, f: int, value: float) -> void:
	var s := _stats(p, f)
	s.s += 1
	s.m += value


func spend(p: int, f: int, dt: float) -> void:
	_stats(p, f).t += dt


## Chiffres de tous les étages additionnés.
func overall() -> Dictionary:
	var out := {"b": 0, "s": 0, "m": 0.0, "t": 0.0}
	for k in floors:
		for x in out:
			out[x] += floors[k][x]
	return out
