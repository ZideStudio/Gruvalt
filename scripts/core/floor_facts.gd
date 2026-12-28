class_name FloorFacts
extends RefCounted
## Faits d'un étage de n'importe quelle ascension (phase), lus dans balance.json : grille, minerais, épreuves, boss,
## prix, déblocages ; et ce que le joueur en a découvert. Pour le Registre du terminal (TerminalPrison, TerminalOres),
## qui ne montre que la phase en cours.


## Réglages propres à la phase p (phases.<n>), sans changer la vue d'Economy.
static func root(p: int) -> Dictionary:
	return Economy.base.phases[str(p)]


## Étages de mine de la phase p, du plus profond au plus haut.
static func floors_of(p: int) -> Array:
	var r := root(p)
	return range(int(r.floor_min), int(r.last_floor) + 1)


## Étages découverts de la phase p : tous ceux d'une phase passée, sinon jusqu'au plus haut atteint.
static func discovered(p: int) -> Array:
	if p < GameState.phase:
		return floors_of(p)
	if p > GameState.phase:
		return []
	return floors_of(p).filter(func(f): return f <= GameState.max_floor)


## Le 0 : vu à la fin de la phase 1, il reste connu ensuite.
static func is_discovered(p: int, f: int) -> bool:
	if Economy.is_surface(f) or f == 0:
		return GameState.phase > 1
	return f in discovered(p)


## Étages de la phase en cours : [découverts, tous].
static func tally() -> Array:
	return [discovered(GameState.phase).size(), floors_of(GameState.phase).size()]


## Tout ce qu'on sait de l'étage f de la phase p.
static func of(p: int, f: int) -> Dictionary:
	var out := {}
	Economy.within(p, func() -> void:
		var n := Economy.grid_size(f)
		var hs := Economy.heights(f)
		out.grid = n
		out.blocks = hs.reduce(func(a, h): return a + h, 0)
		out.layers = hs.max()
		out.ores = Economy.floor_spec(f).ores.duplicate()
		out.trial = Economy.trial_level(f)
		out.kinds = Economy.trial_kinds(f).duplicate() if out.trial > 0 else []
		out.boss = Economy.is_boss(f)
		if out.boss:
			var b := Economy.boss(f)
			out.time = int(b.time)
			out.rounds = int(b.rounds)
			out.frenzy = int(b.frenzy)
			out.thrown = int(b.blocks)
			out.size = float(b.size)
			out.nubs = int(b.nubs)
			out.gold = int(b.gold)
			out.kinds = Economy.boss_trials(f)
			out.trial = int(b.get("trial", out.trial))
		out.price = Economy.elevator_price(f)
		out.last = Economy.is_last_floor(f)
		out.unlocks = unlocks_at(p, f))
	return out


## Ce que l'étage f de la phase p débloque : onglets, améliorations, et niveaux permis dès cet étage (phases.<p>.caps) :
## [[clé de nom, niveau ou ""]].
static func unlocks_at(p: int, f: int) -> Array:
	var caps: Dictionary = root(p).get("caps", {})
	var levels := {}
	for id in caps:
		if caps[id].has(str(f)):
			levels[id] = str(int(caps[id][str(f)]))
	var out := []
	for id in Economy.data.unlocks:
		var at := Economy.unlock_at(id)
		if at[0] == p and at[1] == f:
			var up: Dictionary = Economy.data.upgrades.get(id, {})
			out.append([TerminalUpgrades.TAB_NAMES.get(id, up.get("name", ("TERM_" + id).to_upper())), levels.get(id, "")])
			levels.erase(id)  # une seule ligne : elle s'ouvre ici, à ce niveau
	for id in levels:
		out.append([Economy.data.upgrades[id].name, levels[id]])
	return out
