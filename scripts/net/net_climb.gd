class_name NetClimb
extends RefCounted
## Avancée des membres du groupe (Wire.CLIMB, WireClimb) : notre annonce au départ de l'ascenseur ou à la chute,
## et l'avis du Chat pour celle d'un autre.


## Annonce au groupe (rien hors groupe).
static func announce(step: WireClimb.Step, floor_num: int) -> void:
	if not Net.in_group():
		return
	var b := WireClimb.climb(step, floor_num, GameState.phase)
	for id in Net.members():
		Net.send(id, b, true)


## Avis du Chat pour une avancée reçue de name ; un étage d'une autre phase que la nôtre reste vague.
static func notice(d: Dictionary, name: String) -> String:
	match d.step:
		WireClimb.Step.SURFACE:
			return Net.tr("NET_CLIMB_SURFACE") % name
		WireClimb.Step.FALL:
			return Net.tr("NET_CLIMB_RANK") % [name, NetPeople.rank(d.phase)]  # titre de la nouvelle phase
	if d.phase != GameState.phase:
		return Net.tr("NET_CLIMB_NEXT") % name
	return Net.tr("NET_CLIMB_FLOOR") % [name, d.floor]
