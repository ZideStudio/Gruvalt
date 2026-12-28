class_name WireRank
extends RefCounted
## Message du résultat d'une épreuve commune (Wire.RANK, TrialRanking), mêmes règles que Wire : taille fixe vérifiée
## avant toute lecture, repère et valeurs bornés, nombres finis. Chacun envoie le sien à tout le groupe à sa fin ; seuls
## ceux de la même épreuve (même repère) le gardent.

const SIZE := 19
const KEY := 0x7F  ## repère sans l'état « fini » (TrialSync.KEY)
const MAX := 1e6  ## au-delà : refusé (temps, vies, distances restent bien en deçà)
const MONEY := 1e15  ## gain ou perte : la borne de l'argent des poses de cabine (Wire)


## Notre résultat : repère de l'épreuve, gagnée ou non, principal (x) et départage (y) (TrialScore), gain ou perte
## d'argent à la fin (stake, RoomTrial).
static func rank(key: int, won: bool, score: Vector2, stake: float) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(SIZE)
	b.encode_u8(0, Wire.RANK)
	b.encode_u8(1, key & KEY)
	b.encode_u8(2, int(won))
	b.encode_float(3, clampf(score.x, -MAX, MAX) if is_finite(score.x) else 0.0)
	b.encode_float(7, clampf(score.y, -MAX, MAX) if is_finite(score.y) else 0.0)
	b.encode_double(11, clampf(stake, -MONEY, MONEY) if is_finite(stake) else 0.0)
	return b


## {key, won, score, stake}, vide si le message est mal formé.
static func read_rank(data: PackedByteArray) -> Dictionary:
	if data.size() != SIZE or data[0] != Wire.RANK or data[1] == 0 or data[1] > KEY or data[2] > 1:
		return {}
	var x := data.decode_float(3)
	var y := data.decode_float(7)
	var stake := data.decode_double(11)
	if not is_finite(x) or not is_finite(y) or absf(x) > MAX or absf(y) > MAX or not is_finite(stake) or absf(stake) > MONEY:
		return {}
	return {"key": int(data[1]), "won": data[2] == 1, "score": Vector2(x, y), "stake": stake}
