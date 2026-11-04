class_name SlotOdds
extends RefCounted
## Machine à sous, sans nœuds : tirage pondéré des trois rouleaux et gain de la ligne (balance.json, "slot").
## Ordre des gains : brelan, puis trois barres mêlées, puis une ou deux cerises n'importe où.


static func data() -> Dictionary:
	return Economy.data.slot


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


## Gain de la ligne : {"mult" (× la mise, 0 = perdu), "kind" ("three", "bars", "cherries" ou ""), "symbol",
## "count"}.
static func payout(line: Array) -> Dictionary:
	var d := data()
	if line[0] == line[1] and line[1] == line[2]:
		return {"mult": float(d.symbols[line[0]].three), "kind": "three", "symbol": line[0], "count": 3}
	if line.all(func(s): return String(s).begins_with("bar")):
		return {"mult": float(d.any_bars), "kind": "bars", "symbol": "bar", "count": 3}
	var n := line.count("cherry")
	return {"mult": float(d.cherries[n]), "kind": "cherries" if n > 0 else "", "symbol": "cherry", "count": n}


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
