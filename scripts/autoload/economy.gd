extends Node
## Autoload : valeurs d'équilibrage (data/balance.json) et formules pures. i = étage - floor_min.
## La partie se joue en phases (trois prévues) : chacune remonte sa propre mine jusqu'au 0, la surface. La phase 1 est
## à la racine du fichier ; une phase suivante (phases.<n>) en remplace les clés (étages, prix, boss) : data est la
## vue de la phase en cours (set_phase), base le fichier entier.

var base: Dictionary
var data: Dictionary
const PHASES := 3  # phases prévues : la jauge des améliorations montre déjà leurs niveaux (crans noirs)
var phase := 1
var _bosses: Array[int] = []  # étages de boss, du plus profond au plus haut (lus une fois : la gaine les demande souvent)


func _init() -> void:
	base = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	set_phase(1)


## Passe aux réglages de la phase p (GameState.phase).
func set_phase(p: int) -> void:
	phase = p if has_phase(p) else 1
	data = base.duplicate()
	data.merge(base.phases[str(phase)], true)  # chaque phase, la 1 comprise, dans phases.<n>
	_bosses.clear()
	for k in data.floors:
		if data.floors[k].get("boss", false):
			_bosses.append(int(k))
	_bosses.sort()


## Construit pour la phase p (salle d'un voisin, vue d'un joueur) : les réglages basculent le temps de fn (synchrone,
## sans await), puis reviennent à la phase en cours.
func within(p: int, fn: Callable) -> void:
	var keep := phase
	if p == keep or not has_phase(p):
		fn.call()
		return
	set_phase(p)
	fn.call()
	set_phase(keep)


func has_phase(p: int) -> bool:
	return base.phases.has(str(p))


## Phase qu'on rejoint en jouant (le 0 de la phase d'avant y mène) ; « dev » : seulement par la console (floor).
func playable(p: int) -> bool:
	return has_phase(p) and not base.get("phases", {}).get(str(p), {}).get("dev", false)


## Le 0 : la surface, au-dessus du dernier étage ; pas un étage de mine (Surface).
func is_surface(f: int) -> bool:
	return f > int(data.last_floor)


func idx(f: int) -> int:
	return f - int(data.floor_min)


## Réglages de l'étage f (grille, couche du dessus, boss, minerais) ; au-delà du dernier (la surface), ceux du
## dernier, sans boss.
func floor_spec(f: int) -> Dictionary:
	if data.floors.has(str(f)):
		return data.floors[str(f)]
	return data.floors[str(int(data.last_floor))].merged({"boss": false}, true)


func grid_size(f: int) -> int:
	return int(floor_spec(f).grid)


## Blocs empilés sur chaque case de l'étage f à chaque largage : la carte `heights` (une chaîne par rangée, un chiffre
## par case, de 0 : case vide, à 5) dessine des structures (pyramides, croix, anneaux…) ; sans carte, un bloc partout.
func heights(f: int) -> Array:
	var n := grid_size(f)
	var rows: Array = floor_spec(f).get("heights", [])
	var out := []
	for i in n * n:
		var r := floori(float(i) / n)
		out.append(int(rows[r][i % n]) if r < rows.size() and i % n < rows[r].length() else 1)
	return out


func is_boss(f: int) -> bool:
	return bool(floor_spec(f).get("boss", false))


## Étages de boss, du plus profond au plus haut.
func boss_floors() -> Array[int]:
	return _bosses


## Boss de l'étage f : temps limite (s), pépites rouges par face, tours des quatre faces, côté du bloc (m), secondes
## perdues par épreuve ratée, difficulté des épreuves ; trials (facultatif) : ceux qu'il peut lancer.
## gold : pépites dorées par face (du temps en plus, gold_time s chacune) ; loot : pépites lâchées à l'explosion, du
## minerai de l'étage ; single (single_red de la phase) : une seule pépite rouge allumée à la fois.
## frenzy : épreuves par salve ; s'il y en a (dernier boss de la phase 2, tous ceux de la 3), les quatre faces se
## jouent à la suite, blocks blocs rouges dans la salle puis la frénésie, rounds tours, et les faces une dernière fois.
func boss(f: int) -> Dictionary:
	var spec: Dictionary = data.bosses.get(str(f), data.bosses[str(boss_floors()[0])])  # à défaut, le premier boss
	return spec.merged({"rounds": 1, "frenzy": 0, "blocks": 0, "gold": 0, "loot": 0, "gold_time": data.get("gold_time", 0),
		"single": data.get("single_red", false)})


## Épreuves que le boss de l'étage f peut lancer : sa liste (trials, sinon trial_kinds), plus ceux que tirent les
## étages qu'il ouvre, jusqu'au boss suivant : chacun s'y voit avant de revenir en salle.
func boss_trials(f: int) -> Array:
	var kinds: Array = boss(f).get("trials", data.trial_kinds).duplicate()
	var g := f + 1
	while g <= int(data.last_floor) and not is_boss(g):
		if trial_level(g) > 0:
			kinds.append_array(trial_kinds(g).filter(func(k): return not k in kinds))
		g += 1
	return kinds


## Épreuves nouveaux au boss de l'étage f (absents du boss d'en dessous ; au premier de la phase, absents des étages
## d'en dessous, s'ils en tirent) : il les joue tous (BossTrial).
func boss_debuts(f: int) -> Array:
	var below := boss_floors().filter(func(b): return b < f)
	var old: Array = []
	if not below.is_empty():
		old = boss_trials(below.max())
	elif range(int(data.floor_min), f).any(func(g): return trial_level(g) > 0):
		old = data.trial_kinds
	return boss_trials(f).filter(func(k): return not k in old)


## Difficulté des épreuves de l'étage f, de 1 à 3 (0 : pas d'épreuve). Elle ne monte qu'aux boss : un étage garde
## celle du boss d'en dessous (balance.json).
func trial_level(f: int) -> int:
	return int(floor_spec(f).get("trial", 0))


## Épreuves que l'étage f peut tirer au hasard : sa liste (trials), sinon celle du boss d'en dessous (ce qu'il a
## montré), sinon ceux de la phase (trial_kinds).
func trial_kinds(f: int) -> Array:
	var spec := floor_spec(f)
	if spec.has("trials"):
		return spec.trials
	var below := boss_floors().filter(func(b): return b < f)
	return boss(below.max()).get("trials", data.trial_kinds) if not below.is_empty() else data.trial_kinds


## Réglage d'une épreuve (trials.<kind> de balance.json) à la difficulté level : une liste en donne un par niveau.
func trial_value(kind: String, key: String, level: int) -> float:
	var v = data.trials[kind][key]
	return float(v[clampi(level, 1, v.size()) - 1] if v is Array else v)


## Poids d'une épreuve au tirage (trials.<kind>.weight) : 3 revient trois fois plus souvent que 1.
func trial_weight(kind: String) -> float:
	return maxf(float(data.trials.get(kind, {}).get("weight", 1.0)), 0.01)


## Épreuves que le jeu peut tirer jusqu'à la phase last, toutes par défaut (listes des phases, des boss, des étages) : les
## autres ne viennent que de la console.
func drawn_trials(last := 99) -> Array:
	var out: Array = []
	for p in base.phases:
		var ph: Dictionary = base.phases[p]
		if int(p) > last:
			continue
		var lists: Array = [ph.get("trial_kinds", [])]
		for b in ph.get("bosses", {}).values():
			lists.append(b.get("trials", []))
		for f in ph.get("floors", {}).values():
			lists.append(f.get("trials", []))
		for l in lists:
			for k in l:
				if not k in out:
					out.append(k)
	return out


## Arrondi vers le bas à un compte rond (gain d'une épreuve) : deux chiffres significatifs, à la dizaine au moins.
func round_down(v: float) -> float:
	if v < 10.0:
		return floorf(v)
	var step := maxf(10.0, pow(10.0, floorf(log(v) / log(10.0)) - 1.0))
	return floorf(v / step) * step


## Matériaux qu'on peut croiser jusqu'à l'étage f de la phase en cours (ceux des phases passées compris), dans l'ordre
## de balance.json (du plus commun au plus rare).
func materials_until(f: int) -> Array:
	var out := []
	for m in data.materials:
		if _met_before(m) or data.floors.keys().any(func(k): return int(k) <= f and data.floors[k].ores.has(m)):
			out.append(m)
	return out


## Matériau présent dans une phase passée.
func _met_before(m: String) -> bool:
	for p in range(1, phase):
		var floors: Dictionary = base.phases[str(p)].floors
		if floors.values().any(func(spec): return spec.ores.has(m)):
			return true
	return false


## Pépites au plus dans le monde, selon le niveau de graphismes (moyen, haut, épique) : elles coûtent au rendu.
func fragment_cap() -> int:
	var caps: Array = data.fragment_cap
	return int(caps[clampi(int(Settings.get_value("graphics")), 0, caps.size() - 1)])


func mat(m: String) -> Dictionary:
	return data.materials[m]


func color(m: String) -> Color:
	return Color.html(mat(m).color)


## Rareté d'un matériau, de 0 (le plus commun) à 1 (le plus rare) : son rang dans balance.json.
func rarity(m: String) -> float:
	var all: Array = data.materials.keys()
	return all.find(m) / maxf(1.0, all.size() - 1.0)


## Coups pour casser un bloc de ce matériau : fixe, un de moins par palier de pioche (au moins 1).
func hits_needed(m: String, tier: int) -> int:
	return maxi(1, int(mat(m).hits) - tier)


## Valeur d'une pépite : celle de son matériau, la même à tous les étages (les plus profonds paient par leurs
## minerais rares, plus fréquents).
func fragment_value(m: String, _f: int) -> float:
	return mat(m).value


## Prix de l'ascenseur pour quitter l'étage f vers le suivant (table de balance.json).
func elevator_price(f: int) -> float:
	return float(data.elevator_prices.get(str(f), 0.0))


func is_last_floor(f: int) -> bool:
	return f >= int(data.last_floor)


## Pioche du palier donné, {} si elle n'existe pas.
func pickaxe(tier: int) -> Dictionary:
	var list: Array = data.pickaxes
	return list[tier] if tier < list.size() else {}


func upgrade(id: String) -> Dictionary:
	return data.upgrades[id]


## Phase et étage qui débloquent un onglet (unlocks : un étage de la phase 1, ou [phase, étage]) ; [1, floor_min] s'il
## n'y en a pas.
func unlock_at(id: String) -> Array:
	var u = data.unlocks.get(id, int(base.phases["1"].floor_min))
	return [int(u[0]), int(u[1])] if u is Array else [1, int(u)]


## Niveau maximal d'une amélioration en phase p : celui de la phase 1, puis chaque palier (tiers) en ajoute un à
## partir de la phase suivante.
func upgrade_max(id: String, p: int) -> int:
	var u := upgrade(id)
	var top := int(u.max)
	var tiers: Array = u.get("tiers", [])
	for k in mini(tiers.size(), p - 1):
		top = int(tiers[k].max)
	return top


## Niveau maximal d'une amélioration en phase p, étage top atteint : celui de la phase, retenu par les caps de la
## phase (phases.<n>.caps.<id> : étage atteint -> niveau maximal), qui dosent l'avancée du joueur. Avant le premier
## cap : ce que permettait la phase d'avant (rien après un reset).
func upgrade_cap(id: String, p: int, top: int) -> int:
	var most := upgrade_max(id, p)
	var caps: Dictionary = _caps(id, p)
	if caps.is_empty():
		return most
	var ph: Dictionary = base.phases[str(p)]
	var reached := 0 if p == 1 or ph.get("reset", false) else upgrade_max(id, p - 1)
	for f in caps:
		if top >= int(f):
			reached = maxi(reached, int(caps[f]))
	return mini(most, reached)


func _caps(id: String, p: int) -> Dictionary:
	return base.phases[str(p)].get("caps", {}).get(id, {})


## Prochain étage de la phase en cours, au-dessus de top, qui relève le plafond d'une amélioration (caps) ; 0 s'il
## n'y en a plus.
func next_cap(id: String, top: int) -> int:
	var best := 0
	for f in _caps(id, phase):
		if int(f) > top and (best == 0 or int(f) < best):
			best = int(f)
	return best


## Palier du niveau lvl : [ses réglages (prix, croissance, pépites), son premier niveau]. Chaque palier repart de son
## propre prix : celui de la phase 2 suit l'argent de la phase 2, pas la croissance de la phase 1.
func _tier(id: String, lvl: int) -> Array:
	var u := upgrade(id)
	if u.get("per_pickaxe", false):
		return [_with_pickaxe(id), 0]
	var out := [u, 0]
	var top := int(u.max)
	for t in u.get("tiers", []):
		if lvl < top:
			break
		out = [t, top]
		top = int(t.max)
	return out


## Amélioration propre à chaque pioche (per_pickaxe : la cadence) : ses réglages, complétés par ceux de la pioche
## en main (pickaxes[].<id> : base, prix, pépites). La forge remet son niveau à zéro (TerminalTabs._forge).
func _with_pickaxe(id: String) -> Dictionary:
	var out := upgrade(id).duplicate()
	out.merge(pickaxe(GameState.pickaxe).get(id, {}), true)
	return out


## Valeur d'une stat améliorable au niveau donné : base + per × niveau.
func upgrade_value(id: String, lvl: int) -> float:
	var u := _with_pickaxe(id) if upgrade(id).get("per_pickaxe", false) else upgrade(id)
	if u.has("steps"):  # valeurs posées niveau par niveau (fusion : 1, 2, 4, 8, 16, 36)
		return float(u.steps[clampi(lvl, 0, u.steps.size() - 1)])
	return u.base + u.per * lvl


## Prix entier, arrondi vers le bas comme l'affichage (UiKit.money tronque) : le prix affiché est celui
## payé (8 × 1,45² = 16,82 affiché 16 demandait 17). La marge absorbe l'erreur des flottants (28 899,999… → 28 900).
func upgrade_cost(id: String, lvl: int) -> float:
	var t := _tier(id, lvl)
	return floorf(t[0].cost * pow(t[0].growth, lvl - t[1]) + 0.001)


## Pépites du stockage personnel demandées par une amélioration au niveau donné ({matériau: nombre}) : multipliées
## par fragment_growth à chaque niveau.
func upgrade_fragments(id: String, lvl: int) -> Dictionary:
	var t := _tier(id, lvl)
	var u: Dictionary = t[0]
	var out := {}
	for m in u.get("fragments", {}):
		out[m] = roundi(u.fragments[m] * pow(float(u.get("fragment_growth", 1.0)), lvl - t[1]))
	return out


## Tire un matériau dans la table de l'étage.
func roll_material(f: int, rng: RandomNumberGenerator) -> String:
	var table: Dictionary = floor_spec(f).ores
	var total := 0.0
	for m in table:
		total += table[m]
	var r := rng.randf() * total
	for m in table:
		r -= table[m]
		if r <= 0.0:
			return m
	return "stone"
