extends Node
## Autoload : cosmétiques du joueur, pas d'une partie (data/cosmetics.json) : skin de la salle et de chaque outil,
## gardés à part et chiffrés comme les sauvegardes (PATH) ; reset ne les efface pas. Un skin saisonnier (salle et
## ascenseur : un même id pour les deux) se gagne en jouant pendant sa saison (Seasons) : il s'équipe seul à son entrée,
## se retire seul à sa sortie (retour au skin d'avant, restore), puis reste à rééquiper à volonté. Skins DLC (cadre
## doré) : à qui possède le DLC (console : dlc).

signal changed  # skin équipé, gagné ou perdu (DLC) : salle, outils et icônes se rhabillent

const PATH := "user://cosmetics.sav"

var data := {}
var owned: Array = []  # skins saisonniers gagnés (ids)
var equipped := {}  # onglet -> skin choisi
var restore := {}  # onglet -> skin d'avant la saison en cours
var season := ""  # saison vue au dernier passage (check_season)
var dlc_forced := false  # console : DLC possédé


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/cosmetics.json"))
	var d = GameState._read_save(PATH)
	if d is Dictionary:
		owned = d.get("owned", [])
		equipped = d.get("equipped", {})
		var r = d.get("restore", {})
		restore = r if r is Dictionary else {"room": str(r)}  # première version : la salle seule
		season = str(d.get("season", ""))


func slots() -> Array:
	return data.slots


func skins(slot: String) -> Array:
	return data.skins[slot]


func skin(slot: String, id: String) -> Dictionary:
	for s in skins(slot):
		if s.id == id:
			return s
	return {}


## Skin d'origine de l'onglet (le premier).
func stock(slot: String) -> String:
	return skins(slot)[0].id


## Skin porté : celui choisi s'il est encore à nous (DLC perdu, fichier abîmé), sinon celui d'origine.
func worn(slot: String) -> String:
	var id := str(equipped.get(slot, ""))
	return id if usable(slot, id) else stock(slot)


func usable(slot: String, id: String) -> bool:
	var s := skin(slot, id)
	if s.is_empty():
		return false
	if s.has("season"):
		return id in owned
	return dlc_owned() if s.get("dlc", false) else true


func dlc_owned() -> bool:
	return dlc_forced  # TODO Steam : Steam.isDLCInstalled(data.dlc_app)


func equip(slot: String, id: String) -> void:
	if not usable(slot, id) or worn(slot) == id:
		return
	equipped[slot] = id
	_save()
	changed.emit()


## Skins à nous (hors ceux d'origine) : clés « onglet:skin » des notifications du terminal.
func news_keys() -> Array:
	var out := []
	for slot in slots():
		for s in skins(slot).slice(1):
			if usable(slot, s.id):
				out.append("%s:%s" % [slot, s.id])
	return out


## Saison du jour comparée à la dernière vue, pour chaque onglet qui a des skins saisonniers : à sa sortie, son skin
## encore porté laisse la place à celui d'avant ; à son entrée, son skin est gagné et porté. 0 : rien de changé,
## 1 : changé, 2 : une saison commence.
func check_season() -> int:
	var now := Seasons.current()
	if now == season:
		return 0
	var old := season
	season = now
	var started := false
	for slot in slots():
		if not old.is_empty() and worn(slot) == _skin_of(slot, old):
			var back := str(restore.get(slot, ""))
			equipped[slot] = back if usable(slot, back) else stock(slot)
		var id := _skin_of(slot, now)
		if id.is_empty():
			continue
		started = true
		if not id in owned:
			owned.append(id)
		if not skin(slot, worn(slot)).has("season"):
			restore[slot] = worn(slot)
		equipped[slot] = id
	_save()
	return 2 if started else 1


## Skin de l'onglet slot pour la saison s ("" s'il n'y en a pas).
func _skin_of(slot: String, s: String) -> String:
	if s.is_empty():
		return ""
	for k in skins(slot):
		if k.get("season", "") == s:
			return k.id
	return ""


## Vrai si l'onglet a des skins saisonniers (sections à la page Cosmétiques).
func seasonal(slot: String) -> bool:
	return skins(slot).any(func(s): return s.has("season"))


## Console : skins gagnés et choix oubliés.
func reset() -> void:
	owned = []
	equipped = {}
	restore = {}
	season = ""
	_save()


func _save() -> void:
	GameState._write_save(PATH, {"owned": owned, "equipped": equipped, "restore": restore, "season": season})
