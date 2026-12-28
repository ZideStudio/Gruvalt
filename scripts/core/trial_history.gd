class_name TrialHistory
extends RefCounted
## Carrière (Registre › Carrière) : les dernières épreuves de salle jouées (hors boss), la plus récente d'abord, MAX au
## plus, sauvegardées avec le carnet (Journal.history). Une entrée : k type, l niveau, w gagnée, s résultat [x, y]
## (TrialScore), m gain ou perte versé, d date (unix), g bonus de groupe ; en épreuve commune classée avec d'autres,
## r : le classement figé à sa fin, tableaux dans l'ordre, une ligne par participant {n pseudo (déjà passé par
## SafeText), c teinte (html), l niveau, w, s, m, p place (0 : aucune), e état (0 fini, 1 pas fini, 2 parti), me : la
## nôtre}. Affichage seul : rien n'y touche la partie. Relue sans confiance (sauvegarde modifiée) : types forcés.

const MAX := 50

var list: Array = []


func add(e: Dictionary) -> void:
	list.push_front(e)
	if list.size() > MAX:
		list.resize(MAX)


## Entrée d'une épreuve finie (RoomTrial._finish).
static func entry(kind: String, level: int, won: bool, score: Vector2, stake: float, group: bool, rows: Array) -> Dictionary:
	return {"k": kind, "l": level, "w": won, "s": [score.x, score.y], "m": stake, "d": int(Time.get_unix_time_from_system()),
		"g": group, "r": rows}


## Entrée retrouvée par sa date (identifiant de la fiche), {} sinon.
func find(d: int) -> Dictionary:
	for e in list:
		if int(e.d) == d:
			return e
	return {}


func to_list() -> Array:
	return list


func from_list(a: Variant) -> void:
	list = []
	if not a is Array:
		return
	for e in a:
		if e is Dictionary and list.size() < MAX:
			list.append(_clean(e))


## Ajoute les épreuves d'un autre carnet (« Général » : toutes les sauvegardes) : les plus récentes, MAX au plus.
func merge(o: TrialHistory) -> void:
	list.append_array(o.list)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.d) > int(b.d))
	if list.size() > MAX:
		list.resize(MAX)


static func _clean(e: Dictionary) -> Dictionary:
	var rows := []
	var r: Variant = e.get("r", [])
	if r is Array:
		for x in r:
			if x is Dictionary and rows.size() < 64:
				rows.append({"n": str(x.get("n", "?")).left(32), "c": str(x.get("c", "ffffff")), "l": int(x.get("l", 1)),
					"w": x.get("w", false) == true, "s": _pair(x.get("s")), "m": float(x.get("m", 0.0)), "p": int(x.get("p", 0)),
					"e": clampi(int(x.get("e", 0)), 0, 2), "me": x.get("me", false) == true})
	return {"k": str(e.get("k", "")), "l": clampi(int(e.get("l", 1)), 1, 3), "w": e.get("w", false) == true, "s": _pair(e.get("s")),
		"m": float(e.get("m", 0.0)), "d": int(e.get("d", 0)), "g": e.get("g", false) == true, "r": rows}


static func _pair(v: Variant) -> Array:
	return [float(v[0]), float(v[1])] if v is Array and v.size() >= 2 else [0.0, 0.0]
