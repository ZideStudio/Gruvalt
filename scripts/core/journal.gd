class_name Journal
extends RefCounted
## Carnet de la partie, sauvegardé avec elle (GameState.journal) : ce que le terminal a déjà montré (notifications,
## TerminalNews), ce que le joueur a trouvé (pépites, épreuves, boss), ses missions (Missions), ses chiffres par
## étage (blocs cassés, temps passé) et ses totaux de partie (Registre › Prison › Général).

signal changed  ## trouvaille, mission ou étoile : le terminal et le grand écran se mettent à jour

var seen := {}  # clé de notification -> valeur déjà vue (une valeur plus haute la rallume : plafond relevé…)
var found := {}  # "ore:m" (dont "ore:red", "ore:golden"), "now:ore:m" (depuis le début de la phase), "trial:kind", "boss", "missions:p:f" -> true
var missions: Array = []  # missions en cours ou à réclamer (Missions), de l'étage et globales
var feats := {}  # mission globale (Feats) -> paliers réclamés ; la dernière réclamée à la fin
var claimed: Array = []  # missions d'étage réclamées depuis le dernier tirage (nouvel étage) : revues, estompées, en bas de la liste
var streak := 0  # épreuves de salle réussies d'affilée
var floors := {}  # "phase:étage" -> {"b": blocs cassés, "s": pépites vendues, "m": argent gagné, "t": secondes passées}
var totals := {}  # fait noté (record : « trial », « boss », « spin »…) -> quantité sur toute la partie
var next_id := 1  # numéro de la prochaine mission
var replay := ""  # morceau d'Écho raté sans avoir jamais été réussi : rejoué à la prochaine (PianoScore.pick)
var songs := {}  # morceau d'Écho -> plus haut niveau réussi : il se rejoue un cran au-dessus (PianoScore.pick)
var group := GroupStats.new()  # statistiques multijoueur (Registre › Statistiques › Multijoueur)
var history := TrialHistory.new()  # dernières épreuves jouées (Registre › Carrière)
## Épreuves de salle jouées (hors boss), par type -> {p : jouées seul, w : gagnées seul, gp : jouées en épreuve
## commune, gw : gagnées en épreuve commune} (Registre › Statistiques › Épreuves).
var trials := {}
var legacy := false  # ancienne sauvegarde : ce qui existe déjà passe pour vu (TerminalNews.pending)
var _queued := false


func clear() -> void:
	seen = {}
	found = {}
	missions = []
	feats = {}
	claimed = []
	streak = 0
	floors = {}
	totals = {}
	next_id = 1
	replay = ""
	songs = {}
	group = GroupStats.new()
	history = TrialHistory.new()
	trials = {}
	legacy = false
	changed.emit()


func to_dict() -> Dictionary:
	return {"seen": seen, "found": found.keys(), "missions": missions, "feats": feats, "claimed": claimed, "streak": streak, "floors": floors, "totals": totals, "next": next_id, "replay": replay, "songs": songs, "group": group.to_dict(), "trials": trials, "history": history.to_list()}


## Relit un carnet sauvegardé (JSON : les nombres reviennent en flottants).
func from_dict(d: Dictionary) -> void:
	clear()
	for k in d.get("seen", {}):
		seen[str(k)] = int(d.seen[k])
	for k in d.get("found", []):
		found[str(k)] = true
	for k in d.get("floors", {}):
		var s: Dictionary = d.floors[k]
		floors[str(k)] = {"b": int(s.get("b", 0)), "s": int(s.get("s", 0)), "m": float(s.get("m", 0.0)), "t": float(s.get("t", 0.0))}
	for k in d.get("totals", {}):
		totals[str(k)] = float(d.totals[k])
	next_id = int(d.get("next", 1))
	streak = int(d.get("streak", 0))
	var f = d.get("feats", {})
	if f is Dictionary:
		for k in f:
			if Feats.has(str(k)):  # pas une mission retirée du jeu
				feats[str(k)] = int(f[k])
	missions = _read(d.get("missions", []))  # après les totaux : les globales y lisent leur compteur
	claimed = _read(d.get("claimed", []))
	replay = str(d.get("replay", ""))
	var sg = d.get("songs", {})
	if sg is Dictionary:
		for k in sg:
			songs[str(k)] = clampi(int(sg[k]), 0, 3)
	var g = d.get("group", {})
	group.from_dict(g if g is Dictionary else {})
	history.from_list(d.get("history", []))
	var tr_d = d.get("trials", {})
	if tr_d is Dictionary:
		for k in tr_d:
			var e = tr_d[k]
			if str(k) in Trials.KINDS and e is Dictionary:
				trials[str(k)] = {"p": int(e.get("p", 0)), "w": int(e.get("w", 0)), "gp": int(e.get("gp", 0)), "gw": int(e.get("gw", 0))}
	changed.emit()


## Missions relues d'une sauvegarde : de l'étage, ou globales (Feats.reread) ; celles qui n'existent plus s'en vont.
func _read(list: Array) -> Array:
	var out := []
	for m in list:
		if not (m is Dictionary and m.has("id") and m.has("kind")):
			continue
		if m.get("feat", false):
			m = Feats.reread(self, m)
			if m.is_empty():
				continue
		elif m.get("pay") is Dictionary and m.has("at"):
			m.merge({"id": int(m.id), "goal": int(m.goal), "n": float(m.n), "pay": Missions.read_pay(m.pay)}, true)
		else:
			continue
		out.append(m)
	return out


## Fin d'une épreuve de salle : vue (trial:), réussie une fois (won: ; ses règles ne s'affichent plus) ; hors boss,
## comptée (record) et relevée, jouée seule ou en épreuve commune (common), gagnée ou non.
func trial_done(kind: String, won: bool, boss: bool, common: bool) -> void:
	find("trial:" + kind)
	if won:
		found["won:" + kind] = true
		_moved(Missions.progress(self, "won", kind, 1.0))
	if boss:
		return
	streak = streak + 1 if won else 0
	_moved(Missions.progress(self, "streak", kind, streak))
	if won:
		record("trial", kind)
	if not trials.has(kind):
		trials[kind] = {"p": 0, "w": 0, "gp": 0, "gw": 0}
	var e: Dictionary = trials[kind]
	e["gp" if common else "p"] += 1
	if won:
		e["gw" if common else "w"] += 1


## Épreuves jouées et gagnées, toutes ensemble : [jouées, gagnées], seul (field « p »), en commune (« gp ») ou les deux
## (« »).
func trial_count(field := "") -> Vector2i:
	var out := Vector2i.ZERO
	for k in trials:
		var e: Dictionary = trials[k]
		if field != "gp":
			out += Vector2i(e.p, e.w)
		if field != "p":
			out += Vector2i(e.gp, e.gw)
	return out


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
	if key.begins_with("ore:") and not found.has("now:" + key):  # aussi déjà connue : « Collectionneur » repart avec la phase 3
		found["now:" + key] = true
		_moved(Missions.progress(self, "ore", key, 1.0))


## Ce qui se passe en jeu, pour les missions (Missions.progress) : what (« break », « sell »…), son détail (minerai,
## épreuve…), sa quantité. Une seule mise à jour par image, même si tout bouge à la fois.
func record(what: String, detail := "", n := 1.0) -> void:
	totals[what] = float(totals.get(what, 0.0)) + (1.0 if what == "boss" else n)  # boss : n est la part du temps restant
	Telemetry.tally(what, detail, 1.0 if what == "boss" else n)
	_moved(Missions.progress(self, what, detail, n))
	if MissionPace.OF.has(what):
		_moved(Missions.progress(self, MissionPace.OF[what], detail, MissionPace.add(what, n)))


## Une mission a avancé (yes) : prévenu une fois, en fin d'image.
func _moved(yes: bool) -> void:
	if yes and not _queued:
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
## Ajoute les chiffres d'un autre carnet (Registre › Statistiques, « Général » : toutes les sauvegardes, SaveTotals) :
## étages, totaux, épreuves, multijoueur, carrière ; rien n'est partagé avec lui.
func merge(o: Journal) -> void:
	for k in o.floors:
		if not floors.has(k):
			floors[k] = {"b": 0, "s": 0, "m": 0.0, "t": 0.0}
		for x in floors[k]:
			floors[k][x] += o.floors[k][x]
	for k in o.totals:
		totals[k] = float(totals.get(k, 0.0)) + float(o.totals[k])
	for k in o.trials:
		if not trials.has(k):
			trials[k] = {"p": 0, "w": 0, "gp": 0, "gw": 0}
		for x in trials[k]:
			trials[k][x] += int(o.trials[k][x])
	group.merge(o.group)
	history.merge(o.history)


func overall() -> Dictionary:
	var out := {"b": 0, "s": 0, "m": 0.0, "t": 0.0}
	for k in floors:
		for x in out:
			out[x] += floors[k][x]
	return out
