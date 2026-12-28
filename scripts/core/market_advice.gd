class_name MarketAdvice
extends RefCounted
## Où vendre rapporte le plus aux cours du moment : « vente recommandée » du Registre (TerminalPrison, TerminalOres), et
## ce que vaudrait une redescente (tirage des pénuries : Shortage). Un étage vaut le prix moyen des pépites qu'on y casse
## (parts de ses minerais × cours), moins le temps d'ascenseur pour y aller puis remonter. Calculé à la demande.


static func cfg() -> Dictionary:
	return Market.cfg().advice


## Étage de travail : le plus haut atteint, hors boss (rien ne s'y vend).
static func home() -> int:
	var f := GameState.max_floor
	while f > int(Economy.data.floor_min) and Economy.is_boss(f):
		f -= 1
	return f


## Étages de mine sous top, n plus bas au plus.
static func below(top: int, n: int) -> Array:
	return range(maxi(int(Economy.data.floor_min), top - n), top).filter(func(f): return not Economy.is_boss(f))


## Prix moyen d'une pépite de l'étage f ; short : comme si ce minerai était en pénurie.
static func average(f: int, short := "") -> float:
	var ores: Dictionary = Economy.floor_spec(f).ores
	var sum := 0.0
	var total := 0.0
	for m in ores:
		sum += float(ores[m]) * _price(m, short)
		total += float(ores[m])
	return sum / maxf(total, 0.001)


static func _price(m: String, short := "") -> float:
	var v := float(Economy.mat(m).value)
	return maxf(Market.price(m, v), roundf(v * Shortage.mult())) if m == short else Market.price(m, v)


## Part de span secondes qui reste pour miner à l'étage f en partant de from, retour à l'étage de travail compris.
static func useful(from: int, f: int, span: float) -> float:
	return maxf(0.0, span - _ride(from, f) - _ride(f, home())) / span


static func _ride(a: int, b: int) -> float:
	return 0.0 if a == b else ElevatorExpress.time(a, b) + float(cfg().doors)


## Étage où vendre maintenant : {floor, ore : ce qui y rapporte le plus, gain : part en plus de l'étage de travail (0 si
## c'est lui)} ; vide tant que la Bourse est fermée. Une pénurie presque finie ne vaut plus le trajet.
static func best() -> Dictionary:
	if not Market.is_open():
		return {}
	var top := home()
	var from := GameState.floor_num
	var span := maxf(1.0, Shortage.left() if not Shortage.ore().is_empty() else float(cfg().span))
	var stay := average(top) * useful(from, top, span)
	var f := top
	var gain := 0.0
	for g in below(top, int(cfg().reach)):
		var v := average(g) * useful(from, g, span)
		if v > stay * float(cfg().margin) and v / maxf(stay, 0.001) - 1.0 > gain:
			f = g
			gain = v / maxf(stay, 0.001) - 1.0
	return {"floor": f, "ore": _main_ore(f), "gain": gain}


## Minerai qui rapporte le plus à l'étage f, aux cours du moment.
static func _main_ore(f: int) -> String:
	var ores: Dictionary = Economy.floor_spec(f).ores
	var out := ""
	for m in ores:
		if out.is_empty() or float(ores[m]) * _price(m) > float(ores[out]) * _price(out):
			out = m
	return out
