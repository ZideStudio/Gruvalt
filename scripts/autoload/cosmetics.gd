extends Node
## Autoload : cosmétiques du joueur, pas d'une partie (data/cosmetics.json) : skin de la salle et de chaque outil,
## gardés à part et chiffrés comme les sauvegardes (PATH) ; reset ne les efface pas. Un skin saisonnier (salle et
## ascenseur : un même id pour les deux) se gagne en jouant pendant sa saison (Seasons) : il s'équipe seul à son entrée,
## se retire seul à sa sortie (retour au skin d'avant, restore), puis reste à rééquiper à volonté. Skins DLC (cadre
## doré) : à qui possède le DLC (console : dlc). Animations de déploiement des outils (ToolDeploy) : listes à part,
## « <outil>_deploy », à la page de l'outil. Skin gagné en jouant (unlock : [phase, étage d'un boss]) : à nous pour
## toujours dès ce boss battu (check_unlocks). Skin prestige (outils et Roombot) : possédé onglet par onglet
## (« <onglet>:<skin> » dans owned) ; son achat reste à faire. Aléatoire (RANDOM, choisi comme un skin) : tiré parmi les
## favoris s'il y en a plus d'un, sinon parmi tous ceux à nous, à chaque nouvelle salle (MineFloor.build_level), et pour
## l'ascenseur quand il se referme sans le joueur après un trajet (Elevator) : le changement ne se voit pas.
## Démo et bêta fermée (Edition.LOCKS) : seul l'origine se porte, les choix du joueur restent sur le disque ; les skins
## de saison et de boss s'y gagnent en silence, pour le jeu complet.

signal changed  # skin équipé, gagné ou perdu (DLC) : salle, outils et icônes se rhabillent

const PATH := "user://cosmetics.sav"
const RANDOM := "random"

var data := {}
var owned: Array = []  # skins gagnés : ids (saison, boss), ou « onglet:skin » (prestige)
var equipped := {}  # onglet -> skin choisi
var restore := {}  # onglet -> skin d'avant la saison en cours
var season := ""  # saison vue au dernier passage (check_season)
var favs := {}  # onglet -> skins favoris (étoile)
var rolled := {}  # onglet -> skin tiré, porté tant que l'onglet est en aléatoire
var dlc_forced := false  # console : DLC possédé
var all_forced := false  # console : tout est à nous, sans rien gagner (skins unlock)


func _init() -> void:  # avant tout _ready : une nouvelle partie (GameState, chargé avant) lit déjà les listes
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/cosmetics.json"))


func _ready() -> void:
	var d = GameState._read_save(PATH)
	if d is Dictionary:
		owned = d.get("owned", [])
		equipped = d.get("equipped", {})
		var r = d.get("restore", {})
		restore = r if r is Dictionary else {"room": str(r)}  # première version : la salle seule
		season = str(d.get("season", ""))
		favs = d.get("favs", {})
		rolled = d.get("rolled", {})


func slots() -> Array:
	return data.slots


func skins(slot: String) -> Array:
	return data.skins[slot]


## Toutes les listes : les onglets et les animations de déploiement.
func lists() -> Array:
	return data.skins.keys()


## Liste des animations de déploiement de l'outil slot ("" s'il n'en a pas).
func deploy(slot: String) -> String:
	return slot + "_deploy" if data.skins.has(slot + "_deploy") else ""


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
	if id == RANDOM:
		id = str(rolled.get(slot, ""))
	return id if usable(slot, id) else stock(slot)


func usable(slot: String, id: String) -> bool:
	if Edition.locked("cosmetics"):
		return id == stock(slot)
	if id == RANDOM:
		return true
	var s := skin(slot, id)
	if s.is_empty():
		return false
	if all_forced:
		return true
	if s.get("prestige", false):
		return "%s:%s" % [slot, id] in owned  # TODO prestige : option d'achat (prix, bouton de la carte), qui ajoute cette clé
	if s.has("season") or s.has("unlock"):
		return id in owned
	return dlc_owned() if s.get("dlc", false) else true


func dlc_owned() -> bool:
	return dlc_forced or all_forced  # TODO Steam : Steam.isDLCInstalled(data.dlc_app)


## Choix de l'onglet : RANDOM, ou le skin porté.
func chosen(slot: String) -> String:
	return RANDOM if is_random(slot) else worn(slot)


func is_random(slot: String) -> bool:
	return str(equipped.get(slot, "")) == RANDOM


func equip(slot: String, id: String) -> void:
	if not usable(slot, id) or chosen(slot) == id:
		return
	if id == RANDOM:
		rolled[slot] = worn(slot)  # rien ne change sous les yeux : le premier tirage attend la prochaine salle
	equipped[slot] = id
	_save()
	changed.emit()


func is_fav(slot: String, id: String) -> bool:
	return id in favs.get(slot, [])


func toggle_fav(slot: String, id: String) -> void:
	var l: Array = favs.get(slot, [])
	if id in l:
		l.erase(id)
	else:
		l.append(id)
	favs[slot] = l
	_save()


## Nouveau tirage des onglets en aléatoire parmi lists : un autre skin que celui porté si possible ; sans favoris, celui
## d'origine seulement sans le DLC. Vrai si l'un change.
func reroll(lists: Array) -> bool:
	var got := false
	for slot in lists:
		if not is_random(slot):
			continue
		var pool := skins(slot).map(func(s): return s.id).filter(func(id): return usable(slot, id))
		var fav := pool.filter(func(id): return is_fav(slot, id))
		if fav.size() > 1:
			pool = fav
		elif dlc_owned() and pool.size() > 1:  # DLC à nous : celui d'origine ne sort plus du tirage
			pool.erase(stock(slot))
		if pool.size() > 1:
			pool.erase(worn(slot))
		var id: String = pool.pick_random()
		if id != worn(slot):
			rolled[slot] = id
			got = true
	if got:
		_save()
	return got


## Skins à nous (hors ceux d'origine) : clés « onglet:skin » des notifications du terminal.
func news_keys() -> Array:
	var out := []
	for slot in lists():
		for s in skins(slot).slice(1):
			if usable(slot, s.id):
				out.append("%s:%s" % [slot, s.id])
	return out


## Saison du jour comparée à la dernière vue, pour chaque onglet qui a des skins saisonniers : à sa sortie, son skin
## encore porté laisse la place à celui d'avant ; à son entrée, son skin est gagné et porté. 0 : rien de changé,
## 1 : changé, 2 : une saison commence.
func check_season() -> int:
	var now := Seasons.current()
	if Edition.locked("cosmetics"):  # gagnés, mais la saison n'est pas notée vue : elle habillera le jeu complet
		var had := owned.size()
		for slot in slots():
			var id := _skin_of(slot, now)
			if not id.is_empty() and not id in owned:
				owned.append(id)
		if owned.size() > had:
			_save()
		return 0
	if now == season:
		return 0
	var old := season
	season = now
	var started := false
	for slot in slots():
		if not old.is_empty() and not is_random(slot) and worn(slot) == _skin_of(slot, old):
			var back := str(restore.get(slot, ""))
			equipped[slot] = back if usable(slot, back) else stock(slot)  # RANDOM compris
		var id := _skin_of(slot, now)
		if id.is_empty():
			continue
		started = true
		if not id in owned:
			owned.append(id)
		if not skin(slot, worn(slot)).has("season"):
			restore[slot] = chosen(slot)
		equipped[slot] = id
	_save()
	return 2 if started else 1


## Skins gagnés en jouant dont le boss est battu : gagnés (pastille au terminal). Vrai si l'un l'est.
func check_unlocks() -> bool:
	var got := false
	for slot in lists():
		for s in skins(slot):
			if s.has("unlock") and not s.id in owned and reached(s.unlock):
				owned.append(s.id)
				got = true
	if got:
		_save()
	return got


## Boss de unlock ([phase, étage]) battu, ou sa phase passée.
func reached(u: Array) -> bool:
	var ph := int(u[0])
	return GameState.phase > ph or (GameState.phase == ph and GameState.boss_beaten(int(u[1])))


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
	favs = {}
	rolled = {}
	season = ""
	_save()


func _save() -> void:
	GameState._write_save(PATH, {"owned": owned, "equipped": equipped, "restore": restore, "season": season,
		"favs": favs, "rolled": rolled})
