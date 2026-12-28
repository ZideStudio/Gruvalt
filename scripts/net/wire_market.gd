class_name WireMarket
extends RefCounted
## Signal des cours du marché (MarketSync), de l'hôte, mêmes règles que Wire : taille vérifiée avant toute lecture, valeurs
## bornées. MARKET : [type, tour (1 : un cycle tombe ; 0 : mise à l'heure), dixièmes de seconde déjà passés (u16)].
## Aucune cote n'y passe : chacun a ses cours.

const _SIZE := 4


static func clock(turn: bool, at: float) -> PackedByteArray:
	var b := PackedByteArray([Wire.MARKET, 1 if turn else 0, 0, 0])
	b.encode_u16(2, clampi(roundi(at * 10.0), 0, 0xFFFF))
	return b


## {"turn": bool, "at": secondes}, vide si le message est mal formé (Market.align borne au cycle).
static func read_clock(data: PackedByteArray) -> Dictionary:
	if data.size() != _SIZE or data[0] != Wire.MARKET or data[1] > 1:
		return {}
	return {"turn": data[1] == 1, "at": data.decode_u16(2) / 10.0}
