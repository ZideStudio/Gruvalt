class_name GroupWatch
extends RefCounted
## Relevés du groupe pour les statistiques multijoueur (GroupStats, sauvées avec le carnet : affichage seul), à chaque
## publication de nos données de membre (Net.PUBLISH s), à deux ou plus : temps passé avec chacun ; blocs cassés et
## argent gagné par le groupe : les nôtres d'après le carnet, ceux des autres par les hausses de leurs données de membre
## (k : blocs cassés de leur partie ; m : leur argent), bornées : au-delà du plausible, ignorées.

const BLOCKS_STEP := 20000  ## blocs cassés en un relevé (brise-couches en chaîne compris) : au-delà, ignoré
const MONEY_STEP := 1e15  ## hausse d'argent en un relevé : la borne de la donnée m

static var _last := {}  ## id -> ses données de membre au dernier relevé
static var _blocks := -1.0  ## nos blocs cassés (carnet) au dernier relevé ; -1 : pas encore
static var _money := -1.0  ## notre argent gagné (carnet)


static func tick(dt: float) -> void:
	var g := GameState.journal.group
	var others := Net.members().filter(func(id: int) -> bool: return id != Net.me())
	if others.is_empty():
		_last.clear()
		_blocks = -1.0
		return
	g.add("time", dt)
	var all := GameState.journal.overall()
	if _blocks >= 0.0:
		g.add("blocks", clampf(float(all.b) - _blocks, 0.0, BLOCKS_STEP))
		g.add("money", clampf(float(all.m) - _money, 0.0, MONEY_STEP))
	_blocks = float(all.b)
	_money = float(all.m)
	for id: int in others:
		g.meet(str(id), Net.name_of(id), dt)
		var now := Net.info(id)
		var was: Dictionary = _last.get(id, {})
		for k in ["k", "m"]:
			if now.has(k) and was.has(k):
				var up := float(now[k]) - float(was[k])
				if up > 0.0 and up <= (BLOCKS_STEP if k == "k" else MONEY_STEP):
					g.add("blocks" if k == "k" else "money", up)
		_last[id] = now
	for id in _last.keys():
		if not id in others:
			_last.erase(id)
