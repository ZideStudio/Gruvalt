class_name Stash
extends RefCounted
## Contenu de pépites (inventaire, stockage, seau, sacs des voisins) : matériau -> {"n": nombre, "v": valeur totale}.
## Opérations pures, sans signal : GameState prévient lui-même quand les siens changent.


static func total(d: Dictionary) -> int:
	var n := 0
	for m in d:
		n += int(d[m].n)
	return n


static func add(d: Dictionary, m: String, v: float) -> void:
	var e: Dictionary = d.get(m, {"n": 0, "v": 0.0})
	e.n += 1
	e.v += v
	d[m] = e


## Retire une pépite du matériau m et renvoie sa valeur (la moyenne de celles qui restent).
static func remove(d: Dictionary, m: String) -> float:
	var e: Dictionary = d[m]
	var v: float = e.v / e.n
	e.n -= 1
	e.v -= v
	if e.n <= 0:
		d.erase(m)
	return v


## Matériaux, du plus rare au plus commun ; la pierre toujours en dernier.
static func order(d: Dictionary) -> Array:
	var keys := d.keys()
	keys.sort_custom(func(a, b): return a != "stone" and (b == "stone" or Economy.mat(a).value > Economy.mat(b).value))
	return keys


## Matériau d'une pépite tirée au hasard, au prorata des nombres ; "" si le contenu est vide.
static func pick(d: Dictionary) -> String:
	var r := randi() % maxi(total(d), 1)
	for m in d:
		r -= int(d[m].n)
		if r < 0:
			return m
	return ""
