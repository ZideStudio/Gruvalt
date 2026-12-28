class_name SlotOdds
extends RefCounted
## Machine à sous, sans nœuds : mise, tirage pondéré des trois rouleaux et gain de la ligne (balance.json, "slot").
## Ordre des gains : brelan, puis trois barres mêlées, puis une ou deux cerises n'importe où.

enum Tier { NONE, SMALL, BIG, JACKPOT }  # spectacle d'un gain (SlotShow)


static func data() -> Dictionary:
	return Economy.data.slot


## Mise maximale : celle de l'étage le plus haut atteint (phases.<n>.slot_bets), × boost, l'amélioration « Mise ». Elle suit
## les revenus du joueur : la machine reste tentante d'un bout à l'autre de la phase.
static func ceiling(boost: float) -> float:
	var top := 0.0
	var bets: Dictionary = Economy.data.get("slot_bets", {})
	for f in bets:
		if GameState.max_floor >= int(f):
			top = maxf(top, bets[f])
	return _round(top * boost)


## Mise du prochain coup : la part de la maximale choisie par les boutons − et + (slot.stakes).
static func bet() -> float:
	return _round(ceiling(GameState.value("slot_bet")) * data().stakes[GameState.slot_stake])


## Montant rond : les trois chiffres qu'affiche UiKit.money, sans centimes ; ce qu'on lit est ce qu'on paie.
static func _round(v: float) -> float:
	return snappedf(v, maxf(1.0, pow(10.0, floorf(log(maxf(v, 1.0)) / log(10.0)) - 2.0)))


## Symboles, dans l'ordre de balance.json.
static func symbols() -> Array:
	return data().symbols.keys()


## Trois symboles tirés selon leurs poids ; les faces des rouleaux ne font que les montrer.
static func roll(rng: RandomNumberGenerator) -> Array:
	var table: Dictionary = data().symbols
	var total := 0.0
	for s in table:
		total += table[s].weight
	var line := []
	for k in 3:
		var r := rng.randf() * total
		var pick: String = table.keys()[-1]
		for s in table:
			r -= table[s].weight
			if r <= 0.0:
				pick = s
				break
		line.append(pick)
	return line


## Gain de la ligne, × la mise (0 : perdu).
static func payout(line: Array) -> float:
	var d := data()
	if line[0] == line[1] and line[1] == line[2]:
		return d.symbols[line[0]].three
	if line.all(func(s): return String(s).begins_with("bar")):
		return d.any_bars
	return d.cherries[line.count("cherry")]


## Spectacle que vaut un gain de mult × la mise (balance.json, slot.shows : le plus petit gain de chacun).
static func tier(mult: float) -> Tier:
	return data().shows.filter(func(least: float) -> bool: return mult >= least).size() as Tier


## Table des gains affichée sur la machine : [[trois symboles ("" = n'importe lequel)], multiplicateur].
static func pays() -> Array:
	var d := data()
	var out := []
	for s in d.symbols:
		out.append([[s, s, s], int(d.symbols[s].three)])
	out.sort_custom(func(a, b): return a[1] > b[1])
	out.append([["bar", "bar2", "bar3"], int(d.any_bars)])
	out.append([["cherry", "cherry", ""], int(d.cherries[2])])
	out.append([["cherry", "", ""], int(d.cherries[1])])
	return out
