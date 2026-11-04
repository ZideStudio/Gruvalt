class_name Rivals
extends RefCounted
## Joueurs des salles voisines (GameState.rivals) : deux noms différents, une fortune pour appâter, un sac et un
## stockage. Tirés une fois pour toute la partie.


static func generate() -> Array:
	var data: Dictionary = Economy.data.rivals
	var names: Array = data.names.duplicate()
	names.shuffle()
	var out := []
	for k in 2:
		var fortune := exp(lerpf(log(float(data.money[0])), log(float(data.money[1])), randf()))
		out.append({"name": names[k], "money": roundf(fortune), "bag": items(1), "storage": items(4)})
	return out


## Contenu tiré au hasard (matériau -> nombre) ; scale agrandit les quantités (le stockage plus que le sac).
static func items(scale: int) -> Dictionary:
	var out := {}
	for m in [["cobalt", 4], ["iron", 12], ["copper", 25], ["stone", 60]]:
		var count := randi_range(0, m[1] * scale)
		if count > 0:
			out[m[0]] = count
	return out
