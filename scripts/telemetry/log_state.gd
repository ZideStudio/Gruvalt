class_name LogState
extends RefCounted
## Photo de la partie pour les logs d'analyse (Telemetry, ligne « state ») : tout ce qu'il faut pour savoir où en est le
## joueur sans relire ce qui précède. Ni pseudo, ni nom de sauvegarde.


static func take(why: String) -> Dictionary:
	var g := GameState
	var j := g.journal
	var needs := {}
	for id: String in Needs.IDS:
		if Needs.unlocked(id):
			needs[id] = snappedf(Needs.level(id), 0.01)
	var out := {"why": why, "p": g.phase, "f": g.floor_num, "max": g.max_floor, "money": snappedf(g.money, 0.01),
		"next": snappedf(g.unlock_price(g.max_floor), 0.01), "pick": g.pickaxe, "up": g.upgrades,
		"bag": _bag(g.inventory), "bucket": _bag(g.bucket), "store": _bag(g.storage), "tools": g.carried,
		"bosses": g.bosses, "fails": g.boss_fails, "tuto": g.tutorial, "played": roundi(j.overall().t),
		"missions": j.missions.map(func(m: Dictionary) -> Array: return [m.get("fid", m.kind), snappedf(m.n, 0.01), m.goal])}
	if not needs.is_empty():
		out["needs"] = needs
	if g.prestige > 0:
		out["prestige"] = g.prestige + g.prestige_extra
	return out


## Repère de la partie : relie ses sessions entre elles, sans rien en dire.
static func run() -> String:
	return ("gruvalt %d %d" % [GameState.current, GameState.prisoner]).sha256_text().left(6)


static func _bag(d: Dictionary) -> Dictionary:
	var out := {}
	for m in d:
		out[m] = int(d[m].n)
	return out
