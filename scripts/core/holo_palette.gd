class_name HoloPalette
extends RefCounted
## Textes des couleurs d'hologramme (NetColors), lus strictement : favorites d'un joueur (« 3,17,8 », FAVORITES au
## plus) et attribution de l'hôte (« id:c,… », Seating.MAX au plus) ; entiers bornés à COUNT, sans signe ni doublon,
## le reste ignoré. Pur : le fuzz réseau (tools/net_fuzz.gd) les vérifie.

const COUNT := 30  ## couleurs : 10 teintes en trois nuances
const FAVORITES := 3


## Favorites d'une liste (réglages relus du JSON : nombres flottants) : entiers de 0 à COUNT - 1, sans doublon.
static func favorites_of(list: Variant) -> Array[int]:
	var out: Array[int] = []
	if not list is Array:
		return out
	for v in list:
		if typeof(v) in [TYPE_INT, TYPE_FLOAT] and float(v) == floorf(float(v)) and v >= 0 and v < COUNT and int(v) not in out:
			out.append(int(v))
			if out.size() == FAVORITES:
				break
	return out


static func encode_favorites(f: Array[int]) -> String:
	return ",".join(f.map(func(c: int) -> String: return str(c)))


## Favorites reçues (donnée de membre) : FAVORITES entiers au plus, sans signe ni doublon ; le reste ignoré.
static func decode_favorites(s: String) -> Array[int]:
	var out: Array[int] = []
	if s.length() > FAVORITES * 3:
		return out
	for part in s.split(",", false):
		if part.length() <= 2 and part.is_valid_int() and part[0].is_valid_int():
			var v := part.to_int()
			if v < COUNT and v not in out:
				out.append(v)
				if out.size() == FAVORITES:
					break
	return out


## Attribution reçue (donnée du groupe) : id -> couleur, dans l'ordre ; ni id ni couleur deux fois, Seating.MAX au plus.
static func decode(s: String) -> Dictionary:
	var out := {}
	if s.length() > Seating.MAX * 24:
		return out
	var used := {}
	for part in s.split(",", false):
		var kv := part.split(":")
		if kv.size() != 2 or kv[1].length() > 2 or not kv[1].is_valid_int() or not kv[1][0].is_valid_int():
			continue
		var id := Seating.id_of(kv[0])
		var c := kv[1].to_int()
		if id <= 0 or out.has(id) or c >= COUNT or used.has(c):
			continue
		out[id] = c
		used[c] = true
		if out.size() == Seating.MAX:
			break
	return out


static func encode(a: Dictionary) -> String:
	return ",".join(a.keys().map(func(id: int) -> String: return "%d:%d" % [id, a[id]]))
