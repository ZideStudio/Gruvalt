class_name Market
extends RefCounted
## Cours du marché des pépites (écrans du collecteur : MarketScreens ; réglages : balance.json « market »), données pures. Ouvert
## au premier bloc de cuivre de la partie (Journal « market »), d'office après la phase 1. Chaque minerai a une cote x
## (de -1 à 2) : son prix vaut sa valeur × (1 + amplitude de la phase × x), amplitude de baisse ou de hausse. À chaque cycle de jeu, la cote revient un
## peu vers 0 (`recovery`, lente : une baisse dure) et bouge au hasard ; si le cycle a vu au moins `min_sold` pépites
## vendues : un minerai pas vendu du tout monte (demande : celui des étages du bas, qui ne sort plus en haut), un
## minerai qui pèse plus que `share` de l'argent encaissé baisse (saturation : celui qu'on vend en masse). Les minerais délaissés valent donc une redescente. Peu sensible en phase 1, forte en phase 3.
## En groupe, un seul cours pour tous, tenu par l'hôte (MarketSync) : seule l'amplitude reste celle de la phase de chacun.

const HIST := 8  # cours retenus par minerai (flèches des écrans)
const TIERS := 5  # sons de vente (Collector) : très bas, bas, normal, haut, très haut

static var rev := 0  # change à chaque nouveau cours (écrans à redessiner)


static func cfg() -> Dictionary:
	return Economy.data.market


static func is_open() -> bool:
	return GameState.phase > 1 or GameState.journal.has("market")


## Minerais cotés : ceux déjà croisés.
static func ores() -> Array:
	return Economy.materials_until(GameState.max_floor)


## Écart de prix pour une cote de -1 et pour une cote de +1, dans la phase en cours : la hausse peut aller bien plus
## loin que la baisse, sans quoi un minerai du bas ne vaudrait jamais celui du haut (les valeurs doublent d'un
## minerai à l'autre).
static func amplitude() -> Array:
	var a: Array = cfg().amplitude
	return a[clampi(GameState.phase - 1, 0, a.size() - 1)]


static func entry(m: String) -> Dictionary:
	if not GameState.market.has("ores"):
		GameState.market.ores = {}
	if not GameState.market.ores.has(m):
		GameState.market.ores[m] = {"x": 0.0, "sold": 0.0, "n": 0, "hist": [1.0]}
	return GameState.market.ores[m]


## Multiplicateur de prix d'une pépite (1 hors Bourse, ou pour une pépite qui n'est pas un minerai : rouge, dorée).
static func mult(m: String) -> float:
	if not is_open() or not Economy.data.materials.has(m):
		return 1.0
	return rate(m)


## Multiplicateur de la cote de m dans notre phase, Bourse ouverte ou non (hôte d'un groupe : il fait tourner le cours).
static func rate(m: String) -> float:
	var x := float(entry(m).x)
	return 1.0 + x * float(amplitude()[0 if x < 0.0 else 1])


## Prix de vente rond d'une pépite de valeur v (celui des écrans) : jamais de centimes ni moins de 1 (pierre au plus bas).
static func price(m: String, v: float) -> float:
	return maxf(1.0, roundf(v * mult(m)))


## Son de vente d'une pépite de m (1 : très bas … TIERS : très haut), d'après son prix rond rapporté à sa valeur.
static func tier(m: String) -> int:
	if not is_open() or not Economy.data.materials.has(m):
		return 3
	var v := float(Economy.mat(m).value)
	var r := price(m, v) / v
	var k := 1
	for t in cfg().tiers:
		if r > float(t):
			k += 1
	return k


## Au-dessus de sa valeur de base : la pépite tourne sur les écrans.
static func high(m: String) -> bool:
	var v := float(Economy.mat(m).value)
	return price(m, v) > v


## Prix ronds d'une pépite de m aux derniers cours (courbe des écrans) : ceux qu'on a vraiment pu toucher.
static func prices(m: String) -> Array:
	var v := float(Economy.mat(m).value)
	return entry(m).hist.map(func(k): return maxf(1.0, roundf(v * float(k))))


## Variation du prix affiché depuis le cours précédent (part : 0.1 = +10 %).
static func change(m: String) -> float:
	var p := prices(m)
	return float(p[-1]) / float(p[-2]) - 1.0 if p.size() >= 2 else 0.0


## n pépites de m vendues pour paid : comptées pour la demande et la saturation du cycle.
static func sold(m: String, paid: float, n := 1) -> void:
	if is_open():
		count(m, paid, n)


## Ventes comptées au cycle (les nôtres, ou, hôte d'un groupe, celles qu'un membre relève).
static func count(m: String, paid: float, n: int) -> void:
	if Economy.data.materials.has(m):
		var e := entry(m)
		e.sold = float(e.sold) + paid
		e.n = int(e.get("n", 0)) + n


## Ventes pas encore relevées à l'hôte (m -> [n, argent]), remises à zéro.
static func take_sales() -> Dictionary:
	var out := {}
	for m in GameState.market.get("ores", {}):
		var e := entry(m)
		if int(e.get("n", 0)) > 0:
			out[m] = [int(e.n), float(e.sold)]
		e.sold = 0.0
		e.n = 0
	return out


## Minerais qui sortent d'un étage atteint de notre phase (relevés à l'hôte : la demande).
static func reached() -> Array:
	return Economy.data.materials.keys().filter(func(m): return reachable(m))


## Temps de jeu écoulé ; vrai quand un nouveau cycle vient de tomber. always : hôte d'un groupe, le cours tourne même
## si sa Bourse n'est pas ouverte ; reach : minerais atteints par les membres.
static func advance(delta: float, always := false, reach := []) -> bool:
	if not is_open() and not always:
		return false
	var t := float(GameState.market.get("t", 0.0)) + delta
	var turned := t >= float(cfg().cycle)
	GameState.market.t = fmod(t, float(cfg().cycle))
	if turned:
		cycle(reach)
	return turned


## Cotes de l'hôte (MarketSync) : turn, un nouveau cycle (cours retenu, avertissement) ; sinon une simple mise à niveau.
static func apply(xs: Dictionary, turn: bool) -> void:
	for m in xs:
		if Economy.data.materials.has(m):
			entry(m).x = clampf(float(xs[m]), -1.0, 2.0)
	if turn:
		_turned()
	else:
		for m in xs:
			if Economy.data.materials.has(m):
				entry(m).hist[-1] = rate(m)
		rev += 1


## Cotes de tous les minerais, pour les membres du groupe.
static func rates() -> Dictionary:
	var out := {}
	for m in Economy.data.materials:
		out[m] = float(entry(m).x)
	return out


static func cycle(reach := []) -> void:
	var c := cfg()
	var total := 0.0
	var many := 0
	var all: Array = Economy.data.materials.keys()  # tous : en groupe, d'autres vendent ce qu'on n'a pas croisé
	for m in all:
		total += float(entry(m).sold)
		many += int(entry(m).get("n", 0))
	for m in all:
		var e := entry(m)
		var x := float(e.x) * (1.0 - float(c.recovery))
		if int(e.n) > 0:  # le hasard ne touche que ce qui se vend : un minerai jamais vendu ne passe pas sous sa valeur
			x += randf_range(-1.0, 1.0) * float(c.noise)
		if many >= int(c.min_sold) and total > 0.0:
			var part := float(e.sold) / total
			if int(e.n) == 0 and (reachable(m) or m in reach):  # délaissé, mais sorti d'un étage atteint de la phase
				x += float(c.demand)
			x -= float(c.saturation) * maxf(0.0, part - float(c.share))
		e.x = clampf(x, -1.0, 2.0)
		e.sold = 0.0
		e.n = 0
	_turned()


## Nouveau cours : retenu, écrans à redessiner, et le joueur averti à son prochain passage au collecteur si un prix
## qu'il voit a changé (GameState.market.news).
static func _turned() -> void:
	for m in Economy.data.materials:
		var h: Array = entry(m).hist
		h.append(rate(m))
		if h.size() > HIST:
			h.pop_front()
	rev += 1
	if is_open() and ores().any(func(m): return change(m) != 0.0):
		GameState.market.news = true


## Le minerai m sort-il d'un étage de mine déjà atteint dans la phase en cours ?
static func reachable(m: String) -> bool:
	var fl: Dictionary = Economy.data.floors
	return fl.keys().any(func(k): return int(k) <= GameState.max_floor and not Economy.is_boss(int(k)) and fl[k].ores.has(m))
