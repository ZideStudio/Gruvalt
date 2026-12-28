class_name NetColors
extends RefCounted
## Couleur d'hologramme de chaque joueur, jamais deux fois la même dans un groupe. Chacun choisit jusqu'à FAVORITES
## couleurs, dans l'ordre (réglage `holo_colors`, global, tirée au hasard au premier lancement) et les publie (donnée de
## membre `h`, « 3,17,8 ») ; l'hôte seul tient l'attribution (donnée du groupe `h`, « id:c,… » dans l'ordre
## d'arrivée) : un arrivant prend sa 1re favorite libre, sinon la 2e, la 3e, sinon une libre au hasard ; un membre
## garde la sienne mais reprend une favorite mieux placée qui se libère (départ, favorites changées). COUNT couleurs :
## 10 teintes en trois nuances (HologramShader.tint_of). Textes lus et écrits par HoloPalette (strict).

const COUNT := HoloPalette.COUNT
const FAVORITES := HoloPalette.FAVORITES


static func color(i: int) -> Color:
	return HologramShader.tint_of(clampi(i, 0, COUNT - 1))


## Nos favorites, la première en tête.
static func mine() -> Array[int]:
	return HoloPalette.favorites_of(Settings.get_value("holo_colors"))


## Met la favorite n° slot (0 à 2) à c ; -1 la retire (sauf la première). c déjà plus loin : les deux s'échangent.
static func set_mine(slot: int, c: int) -> void:
	var list := mine()
	if c < 0:
		if slot > 0 and slot < list.size():
			list.remove_at(slot)
	elif slot < list.size():
		var at := list.find(c)
		if at >= 0:
			list[at] = list[slot]
		list[slot] = c
	elif c not in list:
		list.append(c)
	Settings.set_value("holo_colors", list)


## Couleur (indice) de id : celle que l'hôte lui a donnée, sinon sa 1re favorite, sinon celle de sa place ; hors
## groupe, la nôtre.
static func index_of(id: int) -> int:
	if Net.in_group():
		var a := HoloPalette.decode(Net.link.data("h"))
		if a.has(id):
			return a[id]
		var f := mine() if id == Net.me() else HoloPalette.decode_favorites(Net.link.member_data(id, "h"))
		return f[0] if not f.is_empty() else maxi(Net.seats.find(id), 0) % COUNT
	var m := mine()
	return m[0] if not m.is_empty() else 0


static func of(id: int) -> Color:
	return color(index_of(id))


## Couleurs tenues dans le groupe : indice -> membre (présents seulement).
static func holders() -> Dictionary:
	var out := {}
	if not Net.in_group():
		return out
	var a := HoloPalette.decode(Net.link.data("h"))
	var present := Net.members()
	for id in a:
		if id in present:
			out[a[id]] = id
	return out


## Hôte : refait l'attribution pour les membres présents et l'écrit si elle change. Un membre dont les favorites ne
## sont pas encore arrivées attend (la teinte de sa place en attendant).
static func assign(n: Node) -> void:
	if not n.host():
		return
	var link: NetLink = n.link
	var old := HoloPalette.decode(link.data("h"))
	var members: Array[int] = n.members()
	var order: Array[int] = []
	for id in old:
		if id in members:
			order.append(id)
	for id in members:
		if id not in order:
			order.append(id)
	var held := {}  # couleur -> membre qui la tient déjà
	for id in order:
		if old.has(id):
			held[old[id]] = id
	var out := {}
	var taken := {}
	for id in order:
		var favs := mine() if id == link.me else HoloPalette.decode_favorites(link.member_data(id, "h"))
		if favs.is_empty() and not old.has(id):
			continue
		var pick := -1
		for c in favs:
			if not taken.has(c) and held.get(c, id) == id:
				pick = c
				break
		if pick < 0 and old.has(id) and not taken.has(old[id]):
			pick = old[id]
		if pick < 0:
			var free: Array[int] = []
			for c in COUNT:
				if not taken.has(c) and not held.has(c):
					free.append(c)
			if free.is_empty():
				continue
			pick = free.pick_random()
		if old.has(id) and old[id] != pick:
			held.erase(old[id])  # libérée : un membre plus loin peut la prendre
		taken[pick] = true
		out[id] = pick
	var text := HoloPalette.encode(out)
	if text != link.data("h"):
		link.set_data("h", text)
