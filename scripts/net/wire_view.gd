class_name WireView
extends RefCounted
## Messages de la vue d'un joueur regardé (Wire.FRAGS, Wire.VIEW, Wire.LIFT, Wire.LOOK), mêmes règles que Wire : forme
## exacte, valeurs bornées, taille vérifiée avant toute lecture, refus entier si mal formé. FRAGS porte l'heure de
## l'émetteur (ms sur 16 bits, NetClock), comme POSE.

static var _looks := {}  ## liste de cosmétiques -> ids de ses skins, dans l'ordre de data/cosmetics.json
static var _tiers := 0  ## paliers de pioche (balance.json « pickaxes »)


## Pépites : items [[id, position (m, repère de sa salle), indice de matériau ou Wire.GONE], …] ; seq : heure (ms).
static func frags(seq: int, items: Array) -> PackedByteArray:
	var count := mini(items.size(), Wire.MAX_FRAGS)
	var b := PackedByteArray()
	b.resize(4 + count * Wire.FRAG_SIZE)
	b.encode_u8(0, Wire.FRAGS)
	b.encode_u16(1, seq & 0xFFFF)
	b.encode_u8(3, count)
	for i in count:
		var at := 4 + i * Wire.FRAG_SIZE
		b.encode_u16(at, clampi(items[i][0], 0, 0xFFFF))
		for k in 3:
			b.encode_s16(at + 2 + k * 2, clampi(roundi(items[i][1][k] * 100.0), -32767, 32767))
		b.encode_u8(at + 8, clampi(items[i][2], 0, Wire.GONE))
	return b


## {"seq", "items"}, vide si mal formé.
static func read_frags(data: PackedByteArray) -> Dictionary:
	if data.size() < 4 or data[0] != Wire.FRAGS:
		return {}
	var count := data[3]
	if count > Wire.MAX_FRAGS or data.size() != 4 + count * Wire.FRAG_SIZE:
		return {}
	var cap := Wire.frag_cap()
	var mats := Wire.materials().size()
	var items := []
	for i in count:
		var at := 4 + i * Wire.FRAG_SIZE
		var id := data.decode_u16(at)
		var m := data[at + 8]
		if id >= cap or (m >= mats and m != Wire.GONE):
			return {}
		var pos := Vector3(data.decode_s16(at + 2), data.decode_s16(at + 4), data.decode_s16(at + 6)) / 100.0
		items.append([id, pos, m])
	return {"seq": data.decode_u16(1), "items": items}


static func view(state: int, floor_num: int, target: int, scramble: int) -> PackedByteArray:
	var b := PackedByteArray([Wire.VIEW, clampi(state, 0, Wire.View.SCRAMBLED), 0, 0, clampi(scramble, 0, 255)])
	b.encode_s8(2, clampi(floor_num, Wire.FLOORS.x, Wire.FLOORS.y))
	b.encode_s8(3, clampi(target, Wire.FLOORS.x, -Wire.FLOORS.x))
	return b


## {"state", "floor", "target", "scramble"}, vide si mal formé.
static func read_view(data: PackedByteArray) -> Dictionary:
	if data.size() != 5 or data[0] != Wire.VIEW or data[1] > Wire.View.SCRAMBLED:
		return {}
	var f := data.decode_s8(2)
	var t := data.decode_s8(3)
	if f < Wire.FLOORS.x or f > Wire.FLOORS.y or t < Wire.FLOORS.x or t > -Wire.FLOORS.x:  # cible : un étage
		return {}
	return {"state": data[1], "floor": f, "target": t, "scramble": data[4]}


## Ascenseur : ouverture des portes de la cabine et du palier (0 à 1), hauteur de la cabine dans la gaine (m, au
## décimètre), étage affiché, saisie au pavé (ce qui n'est ni « - » ni chiffre est retiré).
static func lift(doors: float, landing: float, cabin_y: float, shown: int, entry: String) -> PackedByteArray:
	var keep := ""
	for c in entry.left(Wire.ENTRY_MAX):
		if c == "-" or c.is_valid_int():
			keep += c
	var b := PackedByteArray([Wire.LIFT, clampi(roundi(doors * 255.0), 0, 255), clampi(roundi(landing * 255.0), 0, 255), 0, 0, 0,
		keep.length()])
	b.encode_s16(3, clampi(roundi(cabin_y * 10.0), -32767, 32767))
	b.encode_s8(5, clampi(shown, Wire.FLOORS.x, Wire.FLOORS.y))
	b.append_array(keep.to_ascii_buffer())
	return b


## {"doors", "landing", "cabin_y", "shown", "entry"}, vide si mal formé.
static func read_lift(data: PackedByteArray) -> Dictionary:
	if data.size() < 7 or data[0] != Wire.LIFT or data[6] > Wire.ENTRY_MAX or data.size() != 7 + data[6]:
		return {}
	var shown := data.decode_s8(5)
	if shown < Wire.FLOORS.x or shown > Wire.FLOORS.y:
		return {}
	var entry := ""
	for i in data[6]:
		var c := data[7 + i]
		if c != 45 and (c < 48 or c > 57):  # « - » ou un chiffre
			return {}
		entry += char(c)
	return {"doors": data[1] / 255.0, "landing": data[2] / 255.0, "cabin_y": data.decode_s16(3) / 10.0, "shown": shown,
		"entry": entry}


## Listes de cosmétiques (triées) et leurs skins : l'indice du skin porté passe sur le réseau (même version partout).
static func look_lists() -> Dictionary:
	if _looks.is_empty():
		var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cosmetics.json"))
		var keys: Array = c.skins.keys()
		keys.sort()
		for k in keys:
			var ids := PackedStringArray()
			for sk in c.skins[k]:
				ids.append(str(sk.id))
			_looks[k] = ids
		var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
		_tiers = (b.pickaxes as Array).size()
	return _looks


## Skins portés : worn (liste -> id, un id inconnu part en skin d'origine), palier de la pioche.
static func look(worn: Dictionary, tier: int) -> PackedByteArray:
	var lists := look_lists()
	var b := PackedByteArray([Wire.LOOK, clampi(tier, 0, maxi(_tiers - 1, 0)), lists.size()])
	for k in lists:
		b.append(maxi((lists[k] as PackedStringArray).find(str(worn.get(k, ""))), 0))
	return b


## {"tier", "skins" : liste -> id}, vide si mal formé.
static func read_look(data: PackedByteArray) -> Dictionary:
	var lists := look_lists()
	if data.size() != 3 + lists.size() or data[0] != Wire.LOOK or data[1] >= _tiers or data[2] != lists.size():
		return {}
	var skins := {}
	var i := 3
	for k in lists:
		var ids: PackedStringArray = lists[k]
		if data[i] >= ids.size():
			return {}
		skins[k] = ids[data[i]]
		i += 1
	return {"tier": data[1], "skins": skins}
