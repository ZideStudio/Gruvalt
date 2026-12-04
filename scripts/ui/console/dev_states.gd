class_name DevStates
## Console : `floor auto` remplace la partie par celle du joueur moyen de tools/balance_sim.py à son arrivée sur un
## étage (argent, améliorations, pioche, stockage), écrite par `balance_sim.py --states` dans data/dev_states.json.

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
	g.money = float(s.money)
	var j := g.journal  # missions remises à zéro : l'arrivée à l'étage (build_level) tire ses contrats
	j.missions = []
	j.feats = {}
	j.claimed = []
	for k in j.found.keys():
		if k.begins_with("missions:"):
			j.found.erase(k)
	j.changed.emit()
	g.items_changed.emit()
	return ""
