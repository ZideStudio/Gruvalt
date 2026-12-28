class_name Seating
extends RefCounted
## Places autour de l'anneau des salles (multijoueur). L'hôte tire la place de chaque arrivant et écrit l'ordre dans
## les données du groupe (`o`) ; chacun en déduit les mêmes voisins. Gauche : place − 1 (côté −x), droite : place + 1.

const MAX := 30  ## joueurs dans un groupe (Steam : 250 par lobby au plus)


## Ordre des places : celui du groupe pour les membres présents, puis les autres triés par identifiant (le temps que
## l'hôte les place) : même résultat chez tous.
static func ring(order: Array[int], members: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for id in order:
		if id in members and id not in out:
			out.append(id)
	var rest: Array[int] = []
	for id in members:
		if id not in out:
			rest.append(id)
	rest.sort()
	out.append_array(rest)
	if out.size() > MAX:
		out.resize(MAX)
	return out


## Voisins de me : [gauche, droite], 0 pour personne. Dès trois, l'anneau se referme ; à deux, un seul côté chacun.
static func sides(seats: Array[int], me: int) -> Array[int]:
	var out: Array[int] = [0, 0]
	var n := seats.size()
	var i := seats.find(me)
	if i < 0 or n < 2:
		return out
	if n == 2:
		out[1 - i] = seats[1 - i]  # le premier a l'autre à sa droite, le second à sa gauche
	else:
		out[0] = seats[(i + n - 1) % n]
		out[1] = seats[(i + 1) % n]
	return out


## L'hôte place un arrivant à une place tirée au hasard (revient à un ordre tiré au sort).
static func seat(order: Array[int], id: int) -> Array[int]:
	var out: Array[int] = order.duplicate()
	if id not in out and out.size() < MAX:
		out.insert(randi_range(0, out.size()), id)
	return out


## Identifiant lu dans un texte reçu : 18 chiffres au plus (un SteamID en a 17 ; pas de dépassement), ni signe ni
## espace, sinon 0.
static func id_of(s: String) -> int:
	if s.is_empty() or s.length() > 18 or not s.is_valid_int() or not s[0].is_valid_int():
		return 0
	return maxi(s.to_int(), 0)


## Liste d'identifiants (« id,id,… ») : au plus count, sans doublon ; tout le reste est ignoré.
static func decode(s: String, count := MAX) -> Array[int]:
	var out: Array[int] = []
	if s.length() > count * 20:
		return out
	for part in s.split(",", false):
		var id := id_of(part)
		if id > 0 and id not in out:
			out.append(id)
			if out.size() == count:
				break
	return out


static func encode(ids: Array[int]) -> String:
	return ",".join(ids.map(func(id: int) -> String: return str(id)))
