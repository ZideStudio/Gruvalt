class_name FloorFacts
extends RefCounted
## Faits d'un étage de n'importe quelle ascension (phase), lus dans balance.json : grille, minerais, événements, boss,
## prix, déblocages ; et ce que le joueur en a découvert. Pour le Registre du terminal (TerminalPrison, TerminalOres),
## qui ne montre que la phase en cours.


## Réglages de la phase p (la phase 1 à la racine), sans changer la vue d'Economy.
static func root(p: int) -> Dictionary:
	return Economy.base if p == 1 else Economy.base.phases[str(p)]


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
		var top := Economy.top_cells(f).size()
		var high := Economy.high_cells(f).size()
		out.grid = n
		out.blocks = n * n + top + high
		out.layers = 3 if high > 0 else 2 if top > 0 else 1
		out.ores = Economy.floor_spec(f).ores.duplicate()
		out.event = Economy.event_level(f)
		out.kinds = Economy.event_kinds(f).duplicate() if out.event > 0 else []
		out.boss = Economy.is_boss(f)
		if out.boss:
			var b := Economy.boss(f)
			out.time = int(b.time)
			out.rounds = int(b.rounds)
			out.size = float(b.size)
			out.nubs = int(b.nubs)
			out.gold = int(b.gold)
			out.kinds = Economy.boss_events(f)
			out.event = int(b.get("event", out.event))
		out.price = Economy.elevator_price(f)
		out.last = Economy.is_last_floor(f)
		out.unlocks = unlocks_at(p, f))
	return out


## Onglets et plafonds d'amélioration que l'étage f de la phase p débloque : [[clé de nom, détail]].
static func unlocks_at(p: int, f: int) -> Array:
	var out := []
	for id in Economy.data.unlocks:
		var at := Economy.unlock_at(id)
		if at[0] == p and at[1] == f:
			out.append([TerminalUpgrades.TAB_NAMES.get(id, ("TERM_" + id).to_upper()), ""])
	for id in Economy.data.upgrades:
		var u: Dictionary = Economy.data.upgrades[id]
		if u.has("caps") and Economy.unlock_at(id)[0] == p and u.caps.has(str(f)):
			out.append([u.name, "%d" % int(u.caps[str(f)])])
	return out
