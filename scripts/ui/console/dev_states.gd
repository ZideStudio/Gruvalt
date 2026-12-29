class_name DevStates
## Console : `floor auto` remplace la partie par celle du joueur moyen de tools/balance_sim.py à son arrivée sur un
## étage (argent, améliorations, pioche, stockage), écrite par `balance_sim.py --states` dans data/dev_states.json, avec
## un carnet cohérent : trouvailles du Registre (minerais, épreuves, boss croisés en dessous), paliers des missions globales
## déjà réclamés, totaux et chiffres des étages joués, leçons des besoins des étages d'en dessous (toutes en phase 3),
## Bourse ouverte si le cuivre est déjà croisé ; les notifications d'avant l'étage passent pour vues, seules celles
## qu'il apporte restent allumées.

const PATH := "res://data/dev_states.json"


## Partie du joueur moyen à l'étage f de la phase en cours (déjà choisie) ; renvoie l'erreur, ou "".
static func apply(f: int) -> String:
	var all: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if not all is Dictionary:
		return "Pas de %s : python3 tools/balance_sim.py --states" % PATH
	var s: Variant = all.get(str(GameState.phase), {}).get(str(f))
	if not s is Dictionary:
		return "Pas de partie simulée au %d (phase %d)" % [f, GameState.phase]
	var g := GameState
	g.upgrades = {}
	for id in s.upgrades:
		g.upgrades[id] = int(s.upgrades[id])
	g.pickaxe = clampi(int(s.pickaxe), 0, Economy.data.pickaxes.size() - 1)
	g.carried = g.TOOLS.filter(g.owns)  # tous les outils achetés sur soi
	g.forge_stage = 0
	g.tools_changed.emit()
	g.storage = {}
	for m in s.storage:
		g.storage[m] = {"n": int(s.storage[m]), "v": int(s.storage[m]) * Economy.fragment_value(m, f)}
	g.inventory = {}
	g.bucket = {}
	g.bosses = Economy.boss_floors().filter(func(b): return b < f)  # les boss d'en dessous sont battus
	g.boss_fails = {}
	g.kicked = 0
	g.comeback = false
	g.max_floor = int(Economy.data.floor_min)  # remonté par floor jusqu'à l'étage de départ
	g.intro = false
	g.tutorial = Tutorial.STEPS.size()
	g.stone_blocks = 0
	g.needs_tuto = []
	for l in NeedsTutorial.LESSONS:
		if _lesson_done(l, f):
			g.needs_tuto.append(l.id)
	g.money = float(s.money)
	var j := g.journal  # l'arrivée à l'étage (build_level) tire ses missions et ouvre les globales
	j.clear()
	var feats: Dictionary = s.get("feats", {})
	for id in feats:
		if Feats.has(id):
			j.feats[str(id)] = int(feats[id])
	for k in s.get("totals", {}):
		j.totals[str(k)] = float(s.totals[k])
	for k in s.get("floors", {}):
		var d: Dictionary = s.floors[k]
		j.floors[str(k)] = {"b": int(d.b), "s": int(d.s), "m": float(d.m), "t": float(d.t)}
	var low := int(Economy.data.floor_min)
	g.max_floor = maxi(low, f - 1)  # le carnet tel qu'au départ de l'étage d'avant
	_discover(j, f)
	TerminalNews.ack_existing()
	g.max_floor = low
	j.changed.emit()
	g.items()
	return ""


## Leçon des besoins déjà faite en arrivant à l'étage f : en phase 2, celles des étages d'en dessous ; toutes après.
static func _lesson_done(l: Dictionary, f: int) -> bool:
	return GameState.phase > 2 or GameState.phase == 2 and int(Needs.spec(l.needs[0]).floor) < f


## Trouvailles avant l'étage f : minerais des étages d'en dessous (phases passées comprises), épreuves qu'ils tirent et
## celles des boss battus, pépites rouges (et dorées, phase à pépite unique) dès un boss battu, premier bonus de la salle.
static func _discover(j: Journal, f: int) -> void:
	for m in Economy.materials_until(f - 1):
		j.found["ore:" + m] = true
	if j.found.has("ore:copper"):
		j.found["market"] = true  # Bourse ouverte au premier bloc de cuivre (InfoTips.copper)
	for k in Feats.ores_before(f):
		j.found[k] = true
	var at := Economy.unlock_at("bonus")
	if GameState.phase > at[0] or GameState.phase == at[0] and f > at[1]:
		j.found[Bonuses.FIRST] = true
		j.found["bonus:" + str(Economy.base.bonuses.first)] = true
	for p in range(1, GameState.phase + 1):
		Economy.within(p, func() -> void:
			var top := int(Economy.data.last_floor) if p < GameState.phase else f - 1
			for g in range(int(Economy.data.floor_min), top + 1):
				if Economy.is_boss(g):
					j.found["boss"] = true
					j.found["ore:red"] = true
					if Economy.data.get("single_red", false):
						j.found["ore:golden"] = true
					for kind in Economy.boss(g).get("trials", Economy.data.trial_kinds):
						j.found["trial:" + kind] = true
				elif Economy.trial_level(g) > 0:
					for kind in Economy.trial_kinds(g):
						j.found["trial:" + kind] = true)
