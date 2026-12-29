class_name SaveTotals
extends RefCounted
## Statistiques de toutes les sauvegardes réunies (Registre › Statistiques, interrupteur « Général ») : le carnet en
## cours, vivant, plus ceux des autres emplacements relus sur le disque (GameState.save_info, migrés), seulement
## quand l'un de leurs fichiers change : la page se refait souvent. Records des mini-jeux du lit : le meilleur.

static var _stamp := ""  # emplacement en cours et dates des autres fichiers, à la dernière lecture
static var _others := Journal.new()
static var _records := {}


## Le carnet cumulé : un nouveau, le vrai n'est jamais touché.
static func journal() -> Journal:
	_refresh()
	var out := Journal.new()
	out.merge(GameState.journal)
	out.merge(_others)
	return out


## Meilleurs scores des mini-jeux du lit (GameState.records), toutes sauvegardes.
static func records() -> Dictionary:
	_refresh()
	var out := GameState.records.duplicate()
	for id in _records:
		out[id] = maxf(float(out.get(id, 0)), float(_records[id]))
	return out


static func _refresh() -> void:
	var stamp := str(GameState.current)
	for i in range(1, GameState.slots() + 1):
		var p := GameState.save_path(i)
		if i != GameState.current:
			stamp += "|%d" % (FileAccess.get_modified_time(p) if FileAccess.file_exists(p) else 0)
	if stamp == _stamp:
		return
	_stamp = stamp
	_others = Journal.new()
	_records = {}
	for i in range(1, GameState.slots() + 1):
		if i == GameState.current:
			continue
		var d := GameState.save_info(i)
		if d.is_empty() or d.get("too_new", false):
			continue
		d = SaveMigrations.migrate(d)
		var j = d.get("journal")
		if j is Dictionary:
			var o := Journal.new()
			o.from_dict(j)
			_others.merge(o)
		var r = d.get("records", {})
		if r is Dictionary:
			for id in r:
				_records[str(id)] = maxf(float(_records.get(str(id), 0)), float(r[id]))
