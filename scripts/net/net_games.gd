class_name NetGames
extends RefCounted
## Parties ouvertes de nos amis (présence Steam `connect`, même version), une ligne par partie : l'ami montré (son
## hôte s'il est notre ami : présence `gh`), ses joueurs (sa donnée `j` lue de loin, sinon présence `gn`, bornée ;
## 0 : inconnu), ses amis favoris. Amis favoris (réglage `favorite_friends`, identifiants en texte : JSON perdrait
## leurs derniers chiffres) : leurs parties d'abord, dans les listes du menu comme pour le multijoueur automatique
## (NetAuto).

const FAVORITES_MAX := 100


## [[ami montré, groupe, joueurs, favoris dedans], …], hors la nôtre : le plus de favoris d'abord, puis le plus de
## joueurs.
static func list(n: Node) -> Array:
	if n.link == null:
		return []
	var by := {}  # groupe -> ligne
	for g in n.link.open_games(n.version()):
		var who: int = g[0]
		var e: Array = by.get_or_add(g[1], [who, g[1], n.link.members_of(g[1]).size(), 0])
		if n.link.presence(who, "gh") == "1":
			e[0] = who
		e[2] = maxi(e[2], players(n.link.presence(who, "gn")))
		if favorite(who):
			e[3] += 1
	var out := by.values()
	out.sort_custom(func(a: Array, b: Array) -> bool:
		return a[3] > b[3] or a[3] == b[3] and (a[2] > b[2] or a[2] == b[2] and a[1] < b[1]))
	return out


## Joueurs d'une partie d'ami où l'on n'est pas, dans l'ordre d'arrivée (vide : pas encore connus).
static func players_of(n: Node, game: int) -> Array[int]:
	if n.link == null:
		return []
	return n.link.members_of(game)


## Nombre de joueurs annoncé par un ami : entier de 1 à Seating.MAX, sinon 0 (inconnu).
static func players(s: String) -> int:
	if s.is_empty() or s.length() > 2 or not s.is_valid_int():
		return 0
	var k := s.to_int()
	return k if k >= 1 and k <= Seating.MAX else 0


static func favorite(id: int) -> bool:
	return str(id) in Settings.get_value("favorite_friends")


static func set_favorite(id: int, on: bool) -> void:
	var ids: Array = Settings.get_value("favorite_friends").duplicate()
	ids.erase(str(id))
	if on:
		ids.append(str(id))
	Settings.store("favorite_friends", ids.slice(-FAVORITES_MAX))
