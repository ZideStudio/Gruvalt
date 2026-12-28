class_name Tutorial
extends Node3D
## Nouvelle partie, à l'étage du départ (enfant de l'étage, comme BossTrial) : des étapes (STEPS) montrées une à une
## dans le panneau d'information du HUD (InfoPanel), le repère (InfoMarker) pointant ce qu'il faut atteindre. Le
## joueur commence dans la cabine éclairée, portes closes (GameState.intro) : il apprend à se déplacer, puis les
## portes s'ouvrent sur une salle éteinte, sans bloc, écrans noirs. Il y entre : les lumières se relancent par
## à-coups (RoomLights.ignite), le grand écran lui souhaite la bienvenue, le premier bloc tombe (les premiers sont de pierre : GameState.stone_blocks). Suivent la
## casse, la vente, le terminal à consulter (prix des gants), l'argent, le stockage, l'achat des gants, l'ascenseur et
## son objectif, et le mot de la fin. Aucune carte minutée avant celui-ci : chaque étape attend son geste.
## L'étape en cours est sauvegardée (GameState.tutorial) et reprend au chargement ; avant l'entrée dans la salle,
## tout recommence. Contenu des étapes (textes, images, repères, conditions) : TutorialSteps.

const STEPS := ["MOVE", "ENTER", "BREAK", "SELL", "POWER", "EARN", "STORE", "UNLOCK", "OBJECTIVE", "END"]
const SELLING := ["SELL", "EARN"]  # une pépite jetée au stockage y vaut un « Non, pas ici ! » (STORE ne la compterait pas)
const MOVES := ["forward", "back", "left", "right"]
const LOOK := 300.0  # souris bougée pour « regarder autour » (px d'écran)
const DROP := 1.2  # de l'allumage au premier bloc (s)
const WELCOME := 5.0  # bienvenue sur le grand écran, à l'allumage (s)
const BG := Color(0.035, 0.045, 0.065)
const SETTLE := 0.4  # bloc posé depuis ce temps : la carte « cassez le bloc » peut le montrer (s)

var w: MineFloor
var card := {}  # carte de l'étape en cours
var keys := {}  # touches de déplacement pressées (MOVE)
var looked := 0.0  # souris bougée (MOVE)
var fired := {}  # faits survenus pendant l'étape (GameState.happened)
var start := {}  # argent et stockage à l'affichage de la carte : EARN et STORE comptent à partir de là
var terminal: Terminal
var _lights: RoomLights
var _held := false  # carte de l'étape retenue : son image attend que le bloc soit posé


func _init(world: MineFloor) -> void:
	w = world


func _ready() -> void:
	GameState.happened.connect(_on_happened)
	terminal = w.terminal
	if GameState.intro:
		GameState.tutorial = 0
		_dark()
	elif GameState.tutorial <= STEPS.find("POWER"):
		_terminal(false)
	_begin()


func step() -> String:
	return STEPS[GameState.tutorial] if GameState.tutorial < STEPS.size() else ""


## Salle d'une nouvelle partie, avant que le joueur y entre : tout éteint, sauf le panneau EXIT (secours) ; cabine
## verrouillée, mains vides (il prend lui-même sa pioche).
func _dark() -> void:
	_lights = RoomLights.new(w)
	_lights.power(false)
	w.board.screen.visible = false
	w.collector.set_powered(false)
	if is_instance_valid(w.storage):
		w.storage.set_powered(false)
	_terminal(false)
	w.elevator.locked = true
	w.player.empty_hands()


func _terminal(on: bool) -> void:
	if terminal:
		terminal.power.on = on
		terminal.power.show()


## Le joueur est entré : la salle se rallume par à-coups (_lit ensuite).
func _light_up() -> void:
	GameState.intro = false
	GameState.save_game()
	if _lights:
		_lights.ignite(self, _lit)
	else:
		_lit()


## Tout est allumé : le grand écran accueille le joueur, le premier bloc tombe.
func _lit() -> void:
	w.board.screen.visible = true
	w.board.show_alert(tr("WELCOME_PRISONER") % GameState.prisoner, BG, UiKit.TEXT)
	w.collector.set_powered(true)
	if is_instance_valid(w.storage):
		w.storage.set_powered(true)
	get_tree().create_timer(DROP, false).timeout.connect(_drop)
	get_tree().create_timer(WELCOME, false).timeout.connect(_welcomed)


func _drop() -> void:
	w.blocks.drop(w.blocks.field.empty_cells())


func _welcomed() -> void:
	if w.board.page == "alert":
		w.board.show_status()


## Étape en cours : sa carte au panneau, son repère.
func _begin() -> void:
	fired.clear()
	start = {}
	if step().is_empty():
		queue_free()
		return
	_held = step() == "BREAK" and not _block_ready()
	if _held:
		return
	if step() == "END":  # le mot de la fin reste encore son temps, mais le tutoriel est fini : musique, épreuves
		GameState.tutorial = STEPS.size()
		GameState.save_game()
		InfoTips.tutorial_end(w)
		queue_free()
		return
	card = TutorialSteps.card(w, step())
	card.on_end = _ended
	w.hud.info.push(card)
	var s := step()
	w.hud.marker.point(func(): return TutorialSteps.target(self, s))
	_cue(TutorialSteps.SCREEN_CUES.get(s, []))


func _cue(keys: Array) -> void:
	if is_instance_valid(terminal):
		terminal.cue.wanted = keys


## Un bloc est posé, et l'est depuis SETTLE (le largage est fini).
func _block_ready() -> bool:
	return TutorialSteps.target(self, "BREAK") != null and BlockFall._now() > w.blocks.fall.guard_until + SETTLE


func _process(_delta: float) -> void:
	if _held and _block_ready():
		_begin()
	if start.is_empty() and not card.is_empty() and is_same(w.hud.info.current, card):
		var stored := {}
		for m in TutorialSteps.frags():
			stored[m] = GameState.stored(m)
		start = {"money": GameState.money, "stored": stored}
	if card.is_empty() or card.done or not TutorialSteps.done(self, step()):
		return
	w.hud.info.complete(card)
	w.hud.marker.point(Callable())
	_cue([])
	_reached(step())


## Ce qu'une étape atteinte déclenche aussitôt, sans attendre que sa carte s'efface.
func _reached(key: String) -> void:
	match key:
		"MOVE":
			w.elevator.locked = false
			w.elevator.intro()
		"ENTER":
			_light_up()


## Carte partie (atteinte, minutée ou passée) : étape suivante.
func _ended() -> void:
	card = {}
	w.hud.marker.point(Callable())
	_cue([])
	GameState.tutorial += 1
	GameState.save_game()
	_begin()


func _input(e: InputEvent) -> void:
	if step() != "MOVE" or card.is_empty():
		return
	for a in MOVES:
		if e.is_action_pressed(a):
			keys[a] = true
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		looked += e.screen_relative.length()


func _on_happened(what: String) -> void:
	fired[what] = true
	if what == "store" and step() in SELLING:
		w.hud.info.warn(tr("TUTO_NOT_HERE"))
		w.sfx.ui("error")


## Étage reconstruit en cours de route (console, sauvegarde changée) : rien ne doit rester derrière.
func _exit_tree() -> void:
	if not card.is_empty() and is_instance_valid(w.hud):
		w.hud.info.drop(card)
	if is_instance_valid(w.hud):
		w.hud.marker.point(Callable())
	_cue([])
	if is_instance_valid(w.elevator):
		w.elevator.locked = false
