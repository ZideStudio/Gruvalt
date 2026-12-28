class_name WireMarket
extends RefCounted
## Messages du cours du marché commun du groupe (MarketSync), mêmes règles que Wire : taille vérifiée avant toute
## lecture, valeurs bornées, matériau par son indice (Wire.materials), jamais deux fois le même.
## MARKET (de l'hôte) : [type, tour (0 : mise à niveau, 1 : nouveau cycle), k, k × (matériau u8, cote s16)].
## SALES (à l'hôte) : [type, minerais atteints (u32, un bit par matériau), k, k × (matériau u8, pépites u16, argent u32)].

const X_SCALE := 10000.0  # cote de -1 à 2 sur 16 bits signés
const MAX_N := 5000  # pépites d'un relevé (quelques secondes de ventes : bien au-delà du possible)
const MAX_PAID := 1000000000  # argent d'un relevé
const _RATE := 3
const _SALE := 7


static func rates(turn: bool, xs: Dictionary) -> PackedByteArray:
	var mats := Wire.materials()
	var b := PackedByteArray([Wire.MARKET, 1 if turn else 0, 0])
	for m in xs:
		var i := mats.find(m)
		if i < 0 or b[2] >= 255:
			continue
		var at := b.size()
		b.resize(at + _RATE)
		b[at] = i
		b.encode_s16(at + 1, roundi(clampf(float(xs[m]), -1.0, 2.0) * X_SCALE))
		b[2] += 1
	return b


## {"turn": bool, "x": {matériau: cote}}, vide si le message est mal formé.
static func read_rates(data: PackedByteArray) -> Dictionary:
	if data.size() < 3 or data[0] != Wire.MARKET or data[1] > 1 or data.size() != 3 + _RATE * data[2]:
		return {}
	var mats := Wire.materials()
	var xs := {}
	for k in data[2]:
		var at := 3 + _RATE * k
		if data[at] >= mats.size() or xs.has(mats[data[at]]):
			return {}
		var x := data.decode_s16(at + 1)
		if x < -X_SCALE or x > 2.0 * X_SCALE:
			return {}
		xs[mats[data[at]]] = x / X_SCALE
	return {"turn": data[1] == 1, "x": xs}


## reach : minerais atteints ; sold : matériau -> [pépites, argent].
static func sales(reach: Array, sold: Dictionary) -> PackedByteArray:
	var mats := Wire.materials()
	var bits := 0
	for m in reach:
		var i := mats.find(m)
		if i >= 0 and i < 32:
			bits |= 1 << i
	var b := PackedByteArray([Wire.SALES, 0, 0, 0, 0, 0])
	b.encode_u32(1, bits)
	for m in sold:
		var i := mats.find(m)
		if i < 0 or b[5] >= 255:
			continue
		var at := b.size()
		b.resize(at + _SALE)
		b[at] = i
		b.encode_u16(at + 1, clampi(int(sold[m][0]), 0, MAX_N))
		b.encode_u32(at + 3, clampi(roundi(float(sold[m][1])), 0, MAX_PAID))
		b[5] += 1
	return b


## {"reach": [matériaux], "sold": {matériau: [pépites, argent]}}, vide si le message est mal formé.
static func read_sales(data: PackedByteArray) -> Dictionary:
	if data.size() < 6 or data[0] != Wire.SALES or data.size() != 6 + _SALE * data[5]:
		return {}
	var mats := Wire.materials()
	var bits := data.decode_u32(1)
	if mats.size() < 32 and bits >> mats.size() != 0:
		return {}
	var reach := []
	for i in mini(mats.size(), 32):
		if bits & (1 << i):
			reach.append(mats[i])
	var sold := {}
	for k in data[5]:
		var at := 6 + _SALE * k
		var n := data.decode_u16(at + 1)
		var paid := data.decode_u32(at + 3)
		if data[at] >= mats.size() or sold.has(mats[data[at]]) or n > MAX_N or paid > MAX_PAID:
			return {}
		sold[mats[data[at]]] = [n, float(paid)]
	return {"reach": reach, "sold": sold}
