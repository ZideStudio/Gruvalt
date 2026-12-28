class_name WireClimb
extends RefCounted
## Message d'avancée d'un membre (Wire.CLIMB), à tout le groupe, mêmes règles que Wire : taille fixe vérifiée avant
## toute lecture, valeurs bornées. Envoyé au départ de l'ascenseur vers un étage jamais atteint (ni repris à un boss
## raté), vers le 0, ou à la chute dans la phase suivante ; avis du Chat écrit chez le
## destinataire (NetClimb). Pur, sans autoload (tools/net_fuzz.gd).

enum Step { FLOOR, SURFACE, FALL }
const SIZE := 4


## Notre avancée : étape, étage visé, phase.
static func climb(step: Step, floor_num: int, phase: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(SIZE)
	b.encode_u8(0, Wire.CLIMB)
	b.encode_u8(1, step)
	b.encode_s8(2, clampi(floor_num, Wire.FLOORS.x, Wire.FLOORS.y))
	b.encode_u8(3, clampi(phase, Wire.PHASES.x, Wire.PHASES.y))
	return b


## {step, floor, phase}, vide si le message est mal formé.
static func read_climb(data: PackedByteArray) -> Dictionary:
	if data.size() != SIZE or data[0] != Wire.CLIMB or data[1] > Step.FALL:
		return {}
	var f := data.decode_s8(2)
	if f < Wire.FLOORS.x or f > Wire.FLOORS.y or data[3] < Wire.PHASES.x or data[3] > Wire.PHASES.y:
		return {}
	return {"step": int(data[1]), "floor": f, "phase": int(data[3])}

