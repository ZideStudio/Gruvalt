extends Node
## Autoload : valeurs d'équilibrage (data/balance.json) et formules pures. i = étage - floor_min.

var data: Dictionary
var _bosses: Array[int] = []  # étages de boss, du plus profond au plus haut (lus une fois : la gaine les demande souvent)


func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	for k in data.floors:
		if data.floors[k].get("boss", false):
			_bosses.append(int(k))
	_bosses.sort()


func idx(f: int) -> int:
	return f - int(data.floor_min)


## Réglages de l'étage f (grille, couche du dessus, boss, minerais) ; au-delà du dernier, ceux du dernier.
func floor_spec(f: int) -> Dictionary:
	return data.floors.get(str(f), data.floors[str(int(data.last_floor))])


func grid_size(f: int) -> int:
	return int(floor_spec(f).grid)


## Cellules qui portent un second bloc par-dessus le premier. En entiers : le JSON donne des flottants, et `in`
## ne confond pas 4 et 4.0.
func top_cells(f: int) -> Array:
	return floor_spec(f).get("top", []).map(func(c): return int(c))


func is_boss(f: int) -> bool:
	return bool(floor_spec(f).get("boss", false))


## Étages de boss, du plus profond au plus haut.
func boss_floors() -> Array[int]:
	return _bosses


## Boss de l'étage f : temps limite (s), pépites rouges par face, tours des quatre faces, côté du bloc (m), secondes
## perdues par événement raté, difficulté des événements ; events (facultatif) : ceux qu'il peut lancer.
func boss(f: int) -> Dictionary:
	var spec: Dictionary = data.bosses.get(str(f), data.bosses[str(boss_floors()[0])])  # à défaut, le premier boss
	return spec.merged({"rounds": 1})


## Difficulté des événements de l'étage f, de 1 à 3 (0 : pas d'événement).
func event_level(f: int) -> int:
	return int(floor_spec(f).get("event", 0))


## Réglage d'un événement (events.<kind> de balance.json) à la difficulté level : une liste en donne un par niveau.
func event_value(kind: String, key: String, level: int) -> float:
	var v = data.events[kind][key]
	return float(v[clampi(level, 1, v.size()) - 1] if v is Array else v)


## Arrondi vers le bas à un compte rond (gain d'un événement) : deux chiffres significatifs, à la dizaine au moins.
func round_down(v: float) -> float:
	if v < 10.0:
		return floorf(v)
	var step := maxf(10.0, pow(10.0, floorf(log(v) / log(10.0)) - 1.0))
	return floorf(v / step) * step


## Matériaux qu'on peut croiser jusqu'à l'étage f, dans l'ordre de balance.json (du plus commun au plus rare).
func materials_until(f: int) -> Array:
	var out := []
	for m in data.materials:
		for k in data.floors:
			if int(k) <= f and floor_spec(int(k)).ores.has(m):
				out.append(m)
				break
	return out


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


## Valeur d'une stat améliorable au niveau donné : base + per × niveau.
func upgrade_value(id: String, lvl: int) -> float:
	return upgrade(id).base + upgrade(id).per * lvl


## Prix entier, arrondi vers le bas comme l'affichage (UiKit.money tronque) : le prix affiché est celui
## payé (8 × 1,45² = 16,82 affiché 16 demandait 17). La marge absorbe l'erreur des flottants (28 899,999… → 28 900).
func upgrade_cost(id: String, lvl: int) -> float:
	return floorf(upgrade(id).cost * pow(upgrade(id).growth, lvl) + 0.001)


## Pépites du stockage personnel demandées par une amélioration au niveau donné ({matériau: nombre}) : multipliées
## par fragment_growth à chaque niveau.
func upgrade_fragments(id: String, lvl: int) -> Dictionary:
	var u := upgrade(id)
	var out := {}
	for m in u.get("fragments", {}):
		out[m] = roundi(u.fragments[m] * pow(float(u.get("fragment_growth", 1.0)), lvl))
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
