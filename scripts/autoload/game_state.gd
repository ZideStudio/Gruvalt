extends Node
## Autoload : état de la partie et sauvegarde JSON chiffrée, sur neuf emplacements solo, trois en démo et en bêta fermée
## (user://save_N.sav, avec la vignette de l'étage en save_N.png ; l'emplacement en cours et la dernière édition jouée
## dans user://saves.json, communs à toutes les éditions). Déclare aussi les actions
## en touches physiques (KEY_W = Z sur un clavier AZERTY) ; un code négatif désigne un bouton de souris.

signal money_changed  ## l'argent a bougé (écrans qui l'affichent, terminal qui grise ses achats)
signal items_changed  ## l'inventaire ou le stockage a bougé (une fois par frame au plus : items())
signal tools_changed  ## outils sur soi ou leur ordre (barre d'outils)
signal happened(what: String)  ## faits que suit le tutoriel : "break" (bloc cassé), "sell" (vendue), "store" (stockée)

const SAVES := 9  # emplacements du jeu complet (slots)
const SAVES_LIMITED := 3  # en démo et en bêta fermée (Edition)
const INDEX_PATH := "user://saves.json"
const SAVE_KEY := "zide-gruvalt-7f3c91ab"
const TOOLS := ["pickaxe", "bucket", "vacuum"]
const SNACKS := 3  # paninis sur soi au plus : trois outils et trois paninis remplissent les six emplacements
const STAKE := 4  # cran de la mise à la machine à sous, au départ : le maximum, celle qui vaut le temps passé devant
## Tous les emplacements possibles : les outils, puis un par panini (panini_1 à panini_3), chacun à la place qu'on lui donne.
## Fin de la phase 2 : le tournevis (Toolbox) et les fusibles du tableau de la cabine, retirés (FuseBox).
const SLOT_IDS := ["pickaxe", "bucket", "vacuum", "panini_1", "panini_2", "panini_3", "screwdriver", "fuse_burnt", "fuse_good"]
const KEYS := {
	"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "jump": KEY_SPACE,
	"grab": KEY_E, "tool_1": KEY_1, "tool_2": KEY_2, "tool_3": KEY_3, "crouch": KEY_C, "toggle_hud": KEY_H, "fullscreen": KEY_F11,
	"inventory": KEY_TAB, "chat": KEY_ENTER, "throw": KEY_Q, "inspect": KEY_Y, "emote": KEY_G,
	"tool_4": KEY_4, "tool_5": KEY_5, "tool_6": KEY_6, "tool_7": KEY_7,
	"hit": -MOUSE_BUTTON_LEFT, "alt": -MOUSE_BUTTON_RIGHT,  # actions principale et secondaire
	"debug_reset": KEY_F9, "console": KEY_QUOTELEFT,
}

var _items_due := false  # items_changed attendu en fin de frame
var money := 0.0:
	set(v):
		money = v
		money_changed.emit()
var online := false  # partie en réseau (à venir) : le menu n'y met pas la partie en pause
var phase := 1  # phase de la partie (Economy.set_phase) : chacune remonte sa propre mine jusqu'au 0
var comeback := false  # arrivée de la phase 2 au fond : le grand écran dit « Déjà de retour ? » (Comeback)
var floor_num := -13
var max_floor := -13  # plus haut étage atteint : l'ascenseur y retourne gratuitement
var objective_seen := false  # prix de l'étage suivant affiché : la porte s'est refermée derrière soi depuis le dernier nouvel étage
var pickaxe := 0
var upgrades := {}  # amélioration -> niveau
var inventory := {}  # l'inventaire (aspirateur, puis sac à dos) : matériau -> {"n": nombre, "v": valeur totale}
var storage := {}  # le stockage personnel, rempli par le collecteur de stockage ; même format, sans limite
var market := {}  # Bourse (Market) : « t » temps du cycle en cours, « ores » minerai -> {x : cote, sold, hist}
var bucket := {}  # le seau (outil 2) : même format, borné par sa capacité ; vidé seulement en le renversant
var bosses := []  # étages dont le boss est battu
var boss_fails := {}  # étage -> boss ratés : on y remonte moins cher (unlock_price)
var kicked := 0  # étage dont le boss vient de chasser le joueur, tant qu'il n'en est pas parti (0 : aucun)
var slot := {"used": 0, "until": 0.0}  # machine à sous : coups joués depuis la dernière recharge, instant de la prochaine (temps Unix)
var slot_stake := STAKE  # cran de sa mise (balance.json, slot.stakes)
var save_name := ""  # nom de la sauvegarde : solo ou multijoueur et sa date de création, sauf si on la renomme
var rivals := []  # joueurs des salles voisines (gauche, droite) : tirés une fois pour toute la partie
var prisoner := 0  # numéro du prisonnier (le joueur), tiré à la création de la partie
var intro := false  # nouvelle partie : du départ dans la cabine close jusqu'à l'entrée dans la salle (Tutorial)
var stone_blocks := 0  # premiers blocs d'une nouvelle partie, toujours de pierre (Blocks), qu'il reste à tirer
var needs_tuto: Array = []  # leçons du tutoriel des besoins faites (NeedsTutorial : food, drink, sleep, toilet)
var needs := {}  # besoins vitaux (Needs) : secondes écoulées depuis le dernier soulagement, par besoin ; « nap_wait » : attente avant le prochain dodo
var records := {}  # meilleurs scores des mini-jeux du lit (Minigames), par jeu
var tutorial := 0  # étape du tutoriel en cours (Tutorial.STEPS) ; au-delà de la dernière, il est fini
var guide := ""  # dernière fiche lue aux Archives du terminal (TerminalArchives) : la page s'y rouvre
var current := 1  # emplacement de sauvegarde en cours
var finished := ""  # édition où cette partie a été finie (EditionEnd : Edition.DEMO ou BETA), "" : aucune
var upgraded := ""  # édition jouée la dernière fois, plus courte que celle-ci : écran d'accueil à montrer (WelcomeScreen)
var _hidden := 0  # emplacement choisi en jeu complet, caché dans cette édition : retrouvé au retour (0 : aucun)
var _frozen := false  # aucun emplacement lisible par cette version (tous plus récents) : la partie n'est jamais écrite
var roombots_off := false  # Roombots arrêtés au terminal : rangés, éteints
var upgrade_tab := "glove"  # dernier onglet des Améliorations choisi au terminal : il s'y rouvre
var switched_off: Array = []  # améliorations interrupteurs (« toggle ») coupées au terminal : achetées, sans effet
var overfill := false  # sac sans limite (bonus « Aspistolet survolté », Bonuses) : jamais sauvegardé
var tools: Array = SLOT_IDS.duplicate()  # ordre des emplacements (outils et paninis mêlés, touches tool_1 à tool_6 dans cet ordre), réglé dans l'inventaire
var carried: Array = ["pickaxe"]  # outils sur soi (dans leur emplacement) ; un outil possédé absent est au sol ou perdu (Items)
## Forge : 1 achetée, l'ancienne pioche reste à rendre au stockage ; 2 rendue (pépites remboursées), la nouvelle reste à
## sortir de la livraison ; 0 rien en cours.
var forge_stage := 0
var fuses := Fuses.START.duplicate()  # tableau électrique de la cabine (Fuses) : porte-fusible -> fusible tenu
var broken: Array = []  # fusibles cassés au tournevis (« big », « small », « motor ») : tous réparés à la mort
var toolbox := ""  # caisse du boss du -1 (phase 2, BossVortex) : "" pas encore, "closed", "open", "taken" (tournevis pris)
var screws := 4  # vis encore sur le capot du tableau électrique
var outside_deaths := 0  # morts au 0 : l'aide des portes s'affiche dès la première, la carte à la deuxième
var glass_said := 0  # phase 3 : 1 + rang du dernier message des vitres au 0 (GlassWords), 0 : aucun
var prestige := 0  # phases 3 finies, jusqu'à prestige.max (balance.json) : chacune repart du fond
var prestige_extra := 0  # prestige supplémentaire : celles finies au-delà (13, puis 13⁺¹, 13⁺²…)
var journal := Journal.new()  # notifications vues, trouvailles, missions, chiffres par étage
var _autosave := Timer.new()


func _ready() -> void:
	for action in KEYS:
		InputMap.add_action(action)
		InputMap.action_add_event(action, input_event(KEYS[action]))
	var f1 := InputEventKey.new()
	f1.physical_keycode = KEY_F1
	InputMap.action_add_event("console", f1)
	DevFile.recall()  # édition forcée par la console : elle décide des emplacements
	_load_index()
	load_game()
	_autosave.wait_time = 300.0
	_autosave.autostart = true
	_autosave.timeout.connect(save_game)
	add_child(_autosave)
	# Intervalle choisi dans les paramètres : Settings, prêt après nous, prévient en les appliquant.
	Settings.changed.connect(func():
		var every := float(Settings.get_value("autosave")) * 60.0
		if not is_equal_approx(every, _autosave.wait_time):
			_autosave.start(every))


## Touche physique (code positif) ou bouton de souris (code négatif).
static func input_event(code: int) -> InputEvent:
	if code < 0:
		var click := InputEventMouseButton.new()
		click.button_index = -code as MouseButton
		return click
	var key := InputEventKey.new()
	key.physical_keycode = code as Key
	return key


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


## Nom d'une nouvelle sauvegarde : solo, ou multijoueur si on joue déjà à plusieurs, et sa date (jj.mm.aa).
func _auto_name() -> String:
	return _dated("SAVE_NAME_MULTI" if online else "SAVE_NAME_SOLO", Time.get_date_dict_from_system())


func _dated(key: String, d: Dictionary) -> String:
	return tr(key) % ("%02d.%02d.%02d" % [d.day, d.month, d.year % 100])


## Nom de la sauvegarde d lue dans path. Sans nom (ancienne sauvegarde) : la date du fichier ; nommée d'une clé brute (tout
## premier lancement, quand les langues se chargeaient trop tard) : le nom prévu, à cette date.
func _name_in(d: Dictionary, path: String) -> String:
	var at := FileAccess.get_modified_time(path)
	var title := str(d.get("name", Time.get_datetime_string_from_unix_time(at, true).left(16)))
	return _dated(title, Time.get_date_dict_from_unix_time(at)) if title == "SAVE_NAME_SOLO" else title


func reset() -> void:
	money = 0.0
	phase = 1
	comeback = false
	Economy.set_phase(phase)
	floor_num = int(Economy.data.floor_min)
	max_floor = floor_num
	objective_seen = false
	pickaxe = 0
	upgrades = {}
	inventory = {}
	storage = {}
	bucket = {}
	market = {}
	bosses = []
	boss_fails = {}
	kicked = 0
	slot = {"used": 0, "until": 0.0}
	slot_stake = STAKE
	tools = SLOT_IDS.duplicate()
	carried = ["pickaxe"]
	tools_changed.emit()
	forge_stage = 0
	fuses = Fuses.START.duplicate()
	broken = []
	toolbox = ""
	screws = 4
	outside_deaths = 0
	glass_said = 0
	prestige = 0
	prestige_extra = 0
	roombots_off = false
	upgrade_tab = "glove"
	switched_off = []
	journal.clear()
	save_name = _auto_name()
	rivals = Rivals.generate()
	prisoner = randi_range(1, int(Economy.data.prisoners))
	intro = true
	needs = {}
	needs_tuto = []
	records = {}
	tutorial = 0
	guide = ""
	finished = ""
	stone_blocks = int(Economy.data.tutorial_stone)
	TerminalNews.ack_existing()  # ce qui est ouvert d'emblée n'a rien de nouveau
	save_game()
	items()


static func save_path(i: int) -> String:
	return "user://save_%d.sav" % i


## JSON chiffré (AES-256) : décourage l'édition à la main, sans plus (la clé est dans le jeu).
static func _read_save(path: String) -> Variant:
	var f := FileAccess.open_encrypted_with_pass(path, FileAccess.READ, SAVE_KEY) if FileAccess.file_exists(path) else null
	return JSON.parse_string(f.get_as_text()) if f else null


static func _write_save(path: String, d: Dictionary) -> void:
	var f := FileAccess.open_encrypted_with_pass(path, FileAccess.WRITE, SAVE_KEY)
	if f:
		f.store_string(JSON.stringify(d))


func shot_path(i: int) -> String:
	return "user://save_%d.png" % i


## Emplacements de l'édition en cours ; les autres restent sur le disque, cachés.
func slots() -> int:
	return SAVES_LIMITED if Edition.limited() else SAVES


## Emplacement en cours (le premier si cette édition le cache), et dernière édition jouée ; une installation d'avant les
## éditions n'en a pas de retenue : elle passe pour complète, sans écran d'accueil.
func _load_index() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH)) if FileAccess.file_exists(INDEX_PATH) else null
	var at := clampi(int(d.get("current", 1)), 1, SAVES) if d is Dictionary else 1
	_hidden = at if at > slots() else 0
	current = at if _hidden == 0 else 1
	var was := Edition.known(str(d.get("edition", ""))) if d is Dictionary else ""
	upgraded = was if Edition.past(was) else ""
	if upgraded.is_empty() and was != Edition.mode():
		_store_index()


## Relit l'emplacement en cours, comme au lancement (édition changée à la console). À l'appelant de sauvegarder avant,
## et de reconstruire le monde après (MineFloor.restart).
func reload() -> void:
	_frozen = false
	_load_index()
	load_game()


## Écran d'accueil vu : il ne reviendra pas.
func welcomed() -> void:
	upgraded = ""
	_store_index()


## Partie finie dans cette édition (EditionEnd) : sa carte le dit (MenuSaves).
func finish() -> void:
	if finished.is_empty() or Edition.past(finished):
		finished = Edition.mode()
	save_game()


## Partie finie dans une édition plus courte, reprise dans celle-ci (EditionEnd) : sa carte ne le dit plus.
func resume() -> void:
	if Edition.past(finished):
		finished = ""
		save_game()


## Résumé d'un emplacement pour le menu (nom, argent, étages) ; {} s'il est vide.
func save_info(i: int) -> Dictionary:
	if i == current and not _frozen:
		return {"name": save_name, "money": money, "max_floor": max_floor, "floor": floor_num, "phase": phase, "finished": finished}
	var d = _read_save(save_path(i))
	if not d is Dictionary:
		return {}
	if SaveMigrations.too_new(d):  # d'une version plus récente du jeu : affichée, jamais jouée ici
		d.too_new = true
	d.name = _name_in(d, save_path(i))
	return d


## Joue l'emplacement i (l'actuel est d'abord sauvegardé ; un emplacement vide commence une partie). À l'appelant
## de reconstruire le monde (MineFloor.restart).
func switch_save(i: int) -> void:
	if save_info(i).get("too_new", false):
		return
	save_game()
	current = i
	_hidden = 0
	_store_index()
	load_game()


func _store_index() -> void:
	var f := FileAccess.open(INDEX_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"current": _hidden if _hidden > 0 else current,
			"edition": Edition.mode() if upgraded.is_empty() else upgraded}))


## Efface l'emplacement i ; si c'est la partie en cours, elle recommence de zéro.
func delete_save(i: int) -> void:
	for path in [save_path(i), shot_path(i)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if i == current:
		_frozen = false
		reset()


func rename_save(i: int, title: String) -> void:
	if i == current and not _frozen:
		save_name = title
		save_game()
		return
	var d := save_info(i)
	if not d.is_empty():
		d.erase("too_new")
		d.name = title
		_write_save(save_path(i), d)


## Nom affiché sur le grand écran (le nôtre).
func player_name() -> String:
	return prisoner_label(Net.my_name(), prisoner)


## « Prisonnier <pseudo Steam> » ; sans pseudo (hors Steam, ou pas encore connu : « ? »), « Prisonnier n°… ».
func prisoner_label(steam: String, n: int) -> String:
	if steam.is_empty() or steam == "?":
		return tr("PRISONER_NUMBER") % n
	return tr("PRISONER_NAME") % steam


func level(id: String) -> int:
	return int(upgrades.get(id, 0))


## Achetée et pas coupée au terminal (interrupteur : « toggle » dans balance.json).
func enabled(id: String) -> bool:
	return level(id) > 0 and not id in switched_off


## Lunettes RA sur le nez : allumées, et pas arrachées par le tourbillon du boss du -1 (stripped).
func glasses() -> bool:
	return enabled("ar_glasses") and not stripped()


func value(id: String) -> float:
	return Economy.upgrade_value(id, level(id))


## Onglet du terminal (aspirateur, sac à dos, machine à sous, collecteur, extracteur) débloqué par l'étage atteint,
## ou par une phase passée ; jamais s'il est fermé dans cette édition.
func available(id: String) -> bool:
	if Edition.locked(id):
		return false
	var at := Economy.unlock_at(id)
	return phase > at[0] or (phase == at[0] and max_floor >= at[1])


## Niveau maximal d'une amélioration pour l'instant (Economy.upgrade_cap).
func cap(id: String) -> int:
	return Economy.upgrade_cap(id, phase, max_floor)


## Fin d'une phase, l'ascenseur tombé au fond de la suivante : nouvelle mine, nouveaux boss ; l'argent, les
## améliorations et les pépites restent.
func start_phase(p: int) -> void:
	phase = p
	Economy.set_phase(p)
	floor_num = int(Economy.data.floor_min)
	max_floor = floor_num
	objective_seen = false
	bosses = []
	boss_fails = {}
	kicked = 0
	comeback = true
	toolbox = ""
	Fuses.reset()
	if Economy.data.get("reset", false):
		_reset_progress()
	save_game()


## Phase 3 finie : un prestige de plus ; au maximum, du prestige supplémentaire.
func climb_prestige() -> void:
	if prestige < int(Economy.base.prestige.max):
		prestige += 1
	else:
		prestige_extra += 1


## Le supplémentaire n'existe qu'au prestige maximum.
func set_prestige(n: int, extra := 0) -> void:
	var top := int(Economy.base.prestige.max)
	prestige = clampi(n, 0, top)
	prestige_extra = maxi(extra, 0) if prestige == top else 0


## Phase qui repart de zéro (balance.json « reset », la 3) : toute la progression (argent, améliorations, pioche,
## outils, stockage, machine à sous, cours de la Bourse, missions pas encore réclamées : Missions.restart) ; le connu
## reste : carnet (Registre, statistiques, missions réclamées), besoins et leurs leçons, records, cosmétiques, cartes
## d'info vues.
func _reset_progress() -> void:
	money = 0.0
	pickaxe = 0
	forge_stage = 0
	upgrades = {}
	inventory = {}
	storage = {}
	bucket = {}
	market = {}
	slot = {"used": 0, "until": 0.0}
	slot_stake = STAKE
	tools = SLOT_IDS.duplicate()
	carried = []  # la pioche tombe de l'extracteur au premier largage (Items) : le tourbillon l'avait prise
	roombots_off = false
	switched_off = []
	Missions.restart(journal)
	tools_changed.emit()
	items()


func vacuum_unlocked() -> bool:
	return level("vacuum") > 0


func bucket_unlocked() -> bool:
	return level("bucket") > 0


## Outil acheté (la pioche l'est toujours), sur soi ou non.
func owns(t: String) -> bool:
	if t == "screwdriver":
		return toolbox == "taken" and phase == 2
	if is_fuse(t):  # sorti du tableau : on l'a sur soi jusqu'à le reposer
		return Fuses.open()
	if stripped():
		return is_snack(t)
	return is_snack(t) or t == "pickaxe" or (t == "bucket" and bucket_unlocked()) or (t == "vacuum" and vacuum_unlocked())


## Le tourbillon du boss du -1 a détruit les outils et les lunettes RA (BossVortex, phases 2 et 3) ; ils reviennent
## après la chute.
func stripped() -> bool:
	return phase >= 2 and not toolbox.is_empty()


## Emplacements : les outils qu'on a sur soi, dans l'ordre de tools ; autant d'emplacements que d'outils.
## Emplacement de panini (« panini_3 ») ?
static func is_snack(id: String) -> bool:
	return id.begins_with("panini")


## Emplacement de fusible (« fuse_burnt » : le grillé), retiré du tableau électrique (FuseBox).
static func is_fuse(id: String) -> bool:
	return id.begins_with("fuse_")


## Genre d'un emplacement (« panini_3 » : « panini »), pour l'icône et le modèle.
static func slot_kind(id: String) -> String:
	return "panini" if is_snack(id) else id


func snack_count() -> int:
	return carried.filter(is_snack).size()


## Premier emplacement de panini libre, ou "" : les six emplacements sont pleins.
func free_snack() -> String:
	for k in SNACKS:
		var id := "panini_%d" % (k + 1)
		if not id in carried:
			return id
	return ""


func tool_slots() -> Array:
	return tools.filter(func(t): return t in carried)


## Nouvel ordre des outils sur soi (inventaire) ; les absents suivent, à leur place relative.
func order_tools(order: Array) -> void:
	tools = order + tools.filter(func(t): return not t in order)
	tools_changed.emit()


## Outil ramassé (true : il prend le premier emplacement libre, après ceux qu'on a sur soi) ou lâché (false).
func carry(t: String, on: bool) -> void:
	carried.erase(t)
	if on:
		order_tools(tool_slots() + [t])
		carried.append(t)
	tools_changed.emit()


func backpack_unlocked() -> bool:
	return level("backpack") > 0


func boss_beaten(f: int) -> bool:
	return f in bosses


## Boss battu : l'étage du dessus est débloqué, gratuitement (unlock_price).
func beat_boss(f: int) -> void:
	if f in bosses:
		return
	bosses.append(f)
	Cosmetics.check_unlocks()  # skins gagnés à ce boss (Moulinet)
	save_game()


## Boss raté : le joueur est chassé de l'étage, qui se reverrouille dès qu'il l'a quitté (leave_kicked).
func kick(f: int) -> void:
	boss_fails[str(f)] = int(boss_fails.get(str(f), 0)) + 1
	kicked = f
	save_game()


## Arrivée sur un autre étage que celui d'où le boss l'a chassé : il faudra repayer pour y remonter.
func leave_kicked() -> void:
	if kicked == 0 or floor_num == kicked:
		return
	if floor_num < kicked:
		max_floor = mini(max_floor, kicked - 1)
	kicked = 0


## Prix de l'ascenseur pour quitter l'étage top vers le suivant : rien au-dessus d'un boss battu ; vers un boss raté, ce que
## paient les ventes seules (les missions de l'étage sont déjà faites), réduit à chaque échec jusqu'au dernier palier de
## boss_retry (balance.json).
func unlock_price(top: int) -> float:
	if boss_beaten(top):
		return 0.0
	var steps: Array = Economy.data.boss_retry
	var fails := int(boss_fails.get(str(top + 1), 0))
	if fails == 0:
		return Economy.elevator_price(top)
	return FloorPay.round_pay(FloorPay.sales(top) * float(steps[mini(fails, steps.size() - 1)]))


func count(m: String) -> int:
	return int(inventory[m].n) if inventory.has(m) else 0


## Pépites de ce matériau dans le stockage personnel (ce que demandent les achats du terminal).
func stored(m: String) -> int:
	return int(storage[m].n) if storage.has(m) else 0


## Places prises dans le sac : avec la fusion, k pépites d'un même minerai n'en prennent qu'une.
func bag_count() -> int:
	var k := fuse()
	var n := 0
	for m in inventory:
		n += ceili(float(inventory[m].n) / k)
	return n


## Pépites d'un même minerai par place du sac (fusion de l'aspistolet, phase 2) : elles en sortent ensemble.
func fuse() -> int:
	return maxi(1, int(value("fuse")))


## Réserve fixe de l'aspirateur, plus le sac à dos une fois débloqué.
func bag_capacity() -> int:
	return int(Economy.data.vacuum_bag) + (int(value("backpack_size")) if backpack_unlocked() else 0)


## Plus de place à l'aspistolet.
func bag_full() -> bool:
	return not overfill and bag_count() >= bag_capacity()


## Met n pépites de valeur totale v dans l'inventaire (une pépite fusionnée en compte plusieurs) ; false s'il est plein.
func store(m: String, v: float, n := 1) -> bool:
	var k := fuse()
	if not overfill and bag_count() - ceili(float(count(m)) / k) + ceili(float(count(m) + n) / k) > bag_capacity():
		return false
	for i in n:
		Stash.add(inventory, m, v / n)
	items()
	return true


func bucket_count() -> int:
	return Stash.total(bucket)


func bucket_capacity() -> int:
	return int(value("bucket_size"))


## Met n pépites de valeur totale v dans le seau ; false s'il n'y a pas la place.
func scoop(m: String, v: float, n := 1) -> bool:
	if bucket_count() + n > bucket_capacity():
		return false
	for i in n:
		Stash.add(bucket, m, v / n)
	items()
	return true


## Retire une pépite du seau et renvoie sa valeur.
func spill(m: String) -> float:
	return _remove(bucket, m)


## Range n pépites de valeur totale v dans le stockage personnel (sans limite).
func deposit(m: String, v: float, n := 1) -> void:
	for i in n:
		Stash.add(storage, m, v / n)
	items()


## Retire une pépite de l'inventaire et renvoie sa valeur.
func take(m: String) -> float:
	return _remove(inventory, m)


## Retire une pépite du stockage et renvoie sa valeur.
func withdraw(m: String) -> float:
	return _remove(storage, m)


func _add(d: Dictionary, m: String, v: float) -> void:
	Stash.add(d, m, v)
	items()


func _remove(d: Dictionary, m: String) -> float:
	var v := Stash.remove(d, m)
	items()
	return v


func save_game() -> void:
	if _frozen:
		return
	_write_save(save_path(current), {SaveMigrations.KEY: SaveMigrations.CURRENT, "name": save_name, "phase": phase, "comeback": comeback, "rivals": rivals, "prisoner": prisoner, "intro": intro, "tutorial": tutorial, "needs": needs, "needs_tuto": needs_tuto, "records": records, "guide": guide, "stone": stone_blocks, "money": money, "floor": floor_num, "max_floor": max_floor, "objective_seen": objective_seen, "pickaxe": pickaxe, "upgrades": upgrades, "inventory": inventory, "storage": storage, "bucket": bucket, "market": market, "bosses": bosses, "boss_fails": boss_fails, "kicked": kicked, "slot": slot, "slot_stake": slot_stake, "tools": tools, "carried": carried, "forge": forge_stage, "fuses": fuses, "broken": broken, "toolbox": toolbox, "screws": screws, "outside_deaths": outside_deaths, "glass_said": glass_said, "finished": finished, "prestige": prestige, "prestige_extra": prestige_extra, "roombots_off": roombots_off, "upgrade_tab": upgrade_tab, "switched_off": switched_off, "journal": journal.to_dict()})


## Charge l'emplacement en cours ; vide ou illisible, une nouvelle partie y commence.
func load_game() -> void:
	var d = _read_save(save_path(current))
	if d is Dictionary and SaveMigrations.too_new(d):
		_refuse()
		return
	if not d is Dictionary:
		reset()
		return
	d = SaveMigrations.migrate(d)
	save_name = _name_in(d, save_path(current))
	rivals = d.get("rivals", [])
	if rivals.size() < 2:
		rivals = Rivals.generate()
	for r in rivals:
		if not r.has("storage"):
			r.storage = Rivals.items(4)
	prisoner = int(d.get("prisoner", 0))
	if prisoner < 1:  # ancienne sauvegarde : son numéro est tiré maintenant
		prisoner = randi_range(1, int(Economy.data.prisoners))
	intro = d.get("intro", false)
	tutorial = int(d.get("tutorial", 1000))  # ancienne sauvegarde : tutoriel fini
	guide = str(d.get("guide", ""))
	finished = Edition.known(str(d.get("finished", "")))
	needs = d.get("needs", {})
	needs_tuto = d.get("needs_tuto", [])
	records = d.get("records", {})
	stone_blocks = int(d.get("stone", 0))
	money = d.get("money", 0.0)
	phase = int(d.get("phase", 1))
	Economy.set_phase(phase)
	phase = Economy.phase  # phase inconnue de cette version : la 1
	comeback = d.get("comeback", false)
	floor_num = clampi(int(d.get("floor", -13)), int(Economy.data.floor_min), int(Economy.data.last_floor))
	pickaxe = int(d.get("pickaxe", 0))
	max_floor = clampi(int(d.get("max_floor", floor_num)), floor_num, int(Economy.data.last_floor))
	objective_seen = d.get("objective_seen", false)
	upgrades = d.get("upgrades", {})
	inventory = d.get("inventory", {})
	storage = d.get("storage", {})
	bucket = d.get("bucket", {})
	market = d.get("market", {})
	bosses = d.get("bosses", []).map(func(f): return int(f))
	boss_fails = d.get("boss_fails", {})
	kicked = int(d.get("kicked", 0))
	slot = d.get("slot", slot)
	slot_stake = clampi(int(d.get("slot_stake", STAKE)), 0, Economy.data.slot.stakes.size() - 1)
	roombots_off = d.get("roombots_off", false)
	upgrade_tab = str(d.get("upgrade_tab", "glove"))
	switched_off = d.get("switched_off", [])
	fuses = Fuses.START.duplicate()
	var fz = d.get("fuses")
	if fz is Dictionary:
		for h in Fuses.HOLDERS:
			fuses[h] = str(fz.get(h, ""))
	broken = d.get("broken", []).filter(func(f): return f in Fuses.FUSES)
	toolbox = str(d.get("toolbox", ""))
	screws = clampi(int(d.get("screws", 4)), 0, 4)
	outside_deaths = int(d.get("outside_deaths", 0))
	glass_said = int(d.get("glass_said", 0))
	set_prestige(int(d.get("prestige", 0)), int(d.get("prestige_extra", 0)))
	Fuses.tidy()
	tools = d.get("tools", []).filter(func(t): return t in SLOT_IDS)
	for t in SLOT_IDS:  # ancienne sauvegarde : les emplacements de paninis suivent
		if not t in tools:
			tools.append(t)
	carried = d.get("carried", TOOLS).filter(func(t): return t in SLOT_IDS and owns(t))  # ancienne sauvegarde : tout sur soi
	forge_stage = clampi(int(d.get("forge", 0)), 0, 2)
	tools_changed.emit()
	var j = d.get("journal")
	if j is Dictionary:
		journal.from_dict(j)
	else:
		journal.clear()
		journal.adopt()
	items()


## Emplacement en cours écrit par une version plus récente du jeu : laissé intact, la partie passe au premier
## emplacement jouable (vide ou lisible) ; s'il n'y en a aucun, une nouvelle partie qui ne s'écrit nulle part.
func _refuse() -> void:
	for i in range(1, slots() + 1):
		if i != current and not save_info(i).get("too_new", false):
			current = i
			_store_index()
			load_game()
			return
	_frozen = true
	reset()


## Inventaire ou stockage changé : signalé une fois par frame, à la fin (l'aspistolet range des centaines de pépites
## d'un coup ; chaque écran ne se refait qu'une fois).
func items() -> void:
	if not _items_due:
		_items_due = true
		_items_now.call_deferred()


func _items_now() -> void:
	_items_due = false
	items_changed.emit()
