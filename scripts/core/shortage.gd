class_name Shortage
extends RefCounted
## Pénurie d'un minerai (Bourse : Market ; réglages : balance.json « market.shortage », une valeur par phase, 0 : aucune) :
## pendant `last` cycles, il se vend au moins `mult` fois sa valeur. Tous les `every` cycles, et seulement si elle vaut
## une redescente : un étage atteint, `reach` plus bas au plus, doit rapporter alors `gain` fois l'étage le plus haut,
## trajet compris (MarketAdvice) ; sinon, ou face à un boss, elle attend le cycle suivant. À chacun la sienne, même en
## groupe : seul le moment est commun (MarketSync). État : GameState.market.short = {m, left, wait}, en cycles.


static func cfg() -> Dictionary:
	return Market.cfg().shortage


static func _of_phase(key: String) -> float:
	var list: Array = cfg()[key]
	return float(list[clampi(GameState.phase - 1, 0, list.size() - 1)])


## Prix d'un minerai en pénurie, en fois sa valeur.
static func mult() -> float:
	return _of_phase("mult")


## Minerai en pénurie, "" s'il n'y en a pas.
static func ore() -> String:
	return str(GameState.market.get("short", {}).get("m", ""))


## Temps qui reste à la pénurie en cours (s), 0 sans pénurie.
static func left() -> float:
	if ore().is_empty():
		return 0.0
	return maxf(0.0, int(GameState.market.short.left) * float(Market.cfg().cycle) - float(GameState.market.get("t", 0.0)))


## « 9:42 »
static func clock() -> String:
	var s := ceili(left())
	return "%d:%02d" % [s / 60, s % 60]


## Un cycle de Bourse vient de tomber (Market.cycle) : la pénurie avance, finit ou commence.
static func turn() -> void:
	var every := int(_of_phase("every"))
	if every <= 0:
		GameState.market.erase("short")
		return
	if not GameState.market.has("short"):  # début de phase : la première laisse le temps de monter
		GameState.market.short = {"m": "", "left": 0, "wait": every}
	var s: Dictionary = GameState.market.short
	s.wait = maxi(int(s.wait) - 1, 0)
	if not str(s.m).is_empty():
		s.left = int(s.left) - 1
		if int(s.left) <= 0:
			s.m = ""
	if str(s.m).is_empty() and int(s.wait) == 0 and not Economy.is_boss(GameState.max_floor):
		var list := candidates()
		if not list.is_empty():
			start(list.pick_random())


static func start(m: String) -> void:
	GameState.market.short = {"m": m, "left": int(cfg().last), "wait": int(_of_phase("every"))}


static func stop() -> void:
	if GameState.market.has("short"):
		GameState.market.short.m = ""


## Minerais dont la pénurie vaudrait une redescente depuis l'étage le plus haut.
static func candidates() -> Array:
	var top := MarketAdvice.home()
	var span := int(cfg().last) * float(Market.cfg().cycle)
	var out := []
	for m in Market.ores():
		var here := MarketAdvice.average(top, m)
		for g in MarketAdvice.below(top, int(_of_phase("reach"))):
			var v := MarketAdvice.average(g, m)
			if v < MarketAdvice.average(g) * float(cfg().gain):  # l'étage doit son intérêt à cette pénurie-là
				continue
			if v * MarketAdvice.useful(top, g, span) >= here * float(cfg().gain):
				out.append(m)
				break
	return out
