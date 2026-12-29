class_name PauseMenu
extends CanvasLayer
## Menu d'Échap, par-dessus le jeu, mis en pause en solo (pas en réseau : `GameState.online`) ; la musique en cours
## continue selon le paramètre `pause_music` : fond flouté et assombri qui apparaît en fondu, textes
## cliquables (survol : couleur, léger grossissement, son), cernés de noir pour rester lisibles si le fond est clair ;
## une option bloquée est assombrie (MenuTheme). Pages : accueil (MenuMain), Sauvegardes (MenuSaves), Multijoueur
## (MenuGroup), Paramètres (MenuSettings), Crédits (MenuCredits) ; écran de fin de la démo et de la bêta fermée
## (EndScreen), écran d'accueil d'une édition plus longue (WelcomeScreen). Par-dessus une page : liste (MenuSelect),
## modale (MenuModal), infobulle (MenuTip), dans le menu lui-même (top) pour rester sous la pioche ; Échap ferme d'abord
## ce qui est ouvert (dismiss). Au lancement, la partie reste en pause derrière le menu tant qu'on ne l'a pas quitté (la
## montée de l'ascenseur ne se joue pas sans le joueur).

const FADE := 0.25
const HOVER_SCALE := 1.06

static var holding := false  ## partie en pause derrière le menu (lancement) : l'écran de chargement ne la relance pas

var world: MineFloor
var is_open := false
var page := "menu"
var settings_tab := 0
var settings_scroll := 0  # défilement de l'onglet de paramètres, gardé quand la page se reconstruit
var saves_page := 0  # trois emplacements par page
var listening := ""  # action qui attend sa nouvelle touche
var sliding := false  # curseur tenu : la page attend son relâchement pour se reconstruire
var renaming := 0  # emplacement qu'on renomme au clavier (0 = aucun)
var name_buffer := ""
var confirm := 0  # emplacement dont on a demandé l'effacement, à confirmer
var resetting := false  # réinitialisation des touches demandée, à confirmer (MenuKeys)
var leaving := Callable()  # sortie de l'onglet Touches qui attend confirmation (conflit restant, MenuKeys)
var dismiss := Callable()  # ferme la liste, la palette ou la modale ouverte par-dessus la page (Échap)
var _bg := ColorRect.new()
var _mat := ShaderMaterial.new()
var _root := Control.new()
var cursor := MenuCursor.new()  # pioche qui remplace la souris
var _fade: Tween
var _amount := 0.0  # flou et opacité du menu, de 0 à 1
var _paused := false  # partie mise en pause par le menu


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var sh := Shader.new()
	sh.code = MenuTheme.BLUR_SHADER
	_mat.shader = sh
	_bg.material = _mat
	add_child(_bg)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = MenuTheme.build()
	_root.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # les textes passent déjà par tr()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cursor)
	var idle := MenuIdle.new()
	idle.menu = self
	add_child(idle)
	Settings.changed.connect(func():
		if _paused:
			_hold_music()
		if is_open and not sliding:
			_go(page))
	MenuGroup.watch(self)


## hold : pause même en réseau, jusqu'à la fermeture (lancement du jeu, écran de fin d'une édition) ; first : page montrée.
func open(hold := false, first := "menu") -> void:
	if is_open:
		return
	is_open = true
	holding = hold
	if hold or not GameState.online:  # en réseau, la partie continue derrière le menu
		_pause(true)
	world.player.menu_open = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	cursor.world = world
	cursor.show_cursor(true)
	listening = ""
	renaming = 0
	confirm = 0
	resetting = false
	leaving = Callable()
	_show(first)
	visible = true
	_fade_to(1.0)


func close() -> void:
	if not is_open:
		return
	is_open = false
	listening = ""
	renaming = 0
	confirm = 0
	resetting = false
	leaving = Callable()
	holding = false
	if _paused:
		_pause(false)
	world.player.menu_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	cursor.show_cursor(false)
	_fade_to(0.0).tween_callback(func():
		if not is_open:
			visible = false)


func _pause(on: bool) -> void:
	_paused = on
	get_tree().paused = on
	_hold_music()


## Musique en cours (salle, boss, épreuve, ascenseur) gardée pendant la pause, selon le paramètre.
func _hold_music() -> void:
	var keep: bool = _paused and Settings.get_value("pause_music")
	world.music.hold(keep)
	world.elevator.sound.hold(keep)


func _fade_to(v: float) -> Tween:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_method(func(a: float):
		_amount = a
		_mat.set_shader_parameter("amount", a)
		_root.modulate.a = a, _amount, v, FADE)
	return _fade


## Saisie (nom d'une sauvegarde, nouvelle touche) avant tout le reste ; Échap y annule.
func _input(e: InputEvent) -> void:
	if not is_open or (renaming == 0 and listening == ""):
		return
	var button: bool = e is InputEventMouseButton and (e.button_index < MOUSE_BUTTON_WHEEL_UP or e.button_index > MOUSE_BUTTON_WHEEL_RIGHT)
	if not (e is InputEventKey or button) or not e.is_pressed() or (e.is_echo() and renaming == 0):  # nom : touche tenue répétée
		return
	get_viewport().set_input_as_handled()
	if renaming > 0:
		if e is InputEventKey:
			MenuSaves.key(self, e)
		return
	if e is InputEventKey and e.keycode != KEY_ESCAPE:
		Settings.bind(listening, e.physical_keycode)
	elif e is InputEventMouseButton:
		Settings.bind(listening, -e.button_index)
	listening = ""
	_go("settings")


## Échap : ouvre le menu (sauf en vue écran ou console), revient au menu depuis une page, ou le ferme.
func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if not is_open:
		if not world.player.locked:
			open()
	elif dismiss.is_valid():
		dismiss.call()
	elif page != "menu":
		MenuKeys.leave(self, _go.bind("menu"))
	else:
		close()


## Change de page après le signal en cours (le texte cliqué est détruit par la reconstruction).
func _go(p: String) -> void:
	_show.call_deferred(p)


func _go_tab(i: int) -> void:
	if i == settings_tab and not leaving.is_valid():
		return
	MenuKeys.leave(self, func():
		settings_tab = i
		settings_scroll = 0
		listening = ""
		_go("settings"))


func _go_saves() -> void:
	saves_page = floori((GameState.current - 1) / float(MenuSaves.PER_PAGE))
	confirm = 0
	_go("saves")


func _listen(action: String) -> void:
	listening = action
	_go("settings")


func _show(p: String) -> void:
	page = p
	dismiss = Callable()
	for c in _root.get_children():
		c.free()
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40 if p == "menu" else 20 if p == EndScreen.PAGE else 28)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16 if p in [EndScreen.PAGE, WelcomeScreen.PAGE] else 24)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	match p:
		"menu":
			MenuMain.build(self, margin)
		"saves":
			MenuSaves.build(self, margin)
		"group":
			MenuGroup.build(self, margin)
		"credits":
			MenuCredits.build(self, margin)
		EndScreen.PAGE:
			EndScreen.build(self, margin)
		WelcomeScreen.PAGE:
			WelcomeScreen.build(self, margin)
		_:
			MenuSettings.build(self, margin)
	wire(_root)


## Calque des pages : les panneaux posés par-dessus (listes, modales, infobulles) y restent sous la pioche.
func top() -> Control:
	return _root


## Sons et survol de tous les boutons sous node (page refaite, ou panneau ouvert par-dessus).
func wire(node: Node) -> void:
	for b in node.find_children("*", "BaseButton", true, false):
		if not b.has_meta("wired"):
			b.set_meta("wired", true)
			_wire(b)


static func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Vide qui prend toute la hauteur libre.
static func _push() -> Control:
	var c := _gap(0)
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


## Couleur propre à un texte cliquable, au repos et au survol.
static func _tint(b: Button, c: Color, hover: Color) -> Button:
	b.add_theme_color_override("font_color", c)
	for s in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(s, hover)
	return b


## Ombre portée colorée : le même texte, décalé, derrière le bouton (enfant : elle grossit avec lui au survol).
static func _shadow(b: Button, c: Color, font: int) -> void:
	var s := Label.new()
	s.text = b.text
	s.show_behind_parent = true
	s.position = Vector2(2, 3)
	s.add_theme_font_size_override("font_size", UiKit.size(font))
	s.add_theme_color_override("font_color", c)
	s.add_theme_color_override("font_outline_color", c)
	b.add_child(s)


## Texte cliquable (sans fond ni cadre) ; parent nul : à placer soi-même. La zone cliquable s'arrête au texte.
static func item(parent: Control, text: String, fn: Callable, font := 18, breakable := false) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", UiKit.size(font))
	if breakable:  # l'action part au second clic (BreakItem, branché par _wire)
		b.set_meta("break_fn", fn)
	elif fn.is_valid():
		b.pressed.connect(fn)
	if parent:
		parent.add_child(b)
	return b


## Survol : un son (plus fort que sur les écrans du jeu), le texte grossit un peu ; clic : un autre son.
func _wire(b: BaseButton) -> void:
	b.mouse_entered.connect(func():
		if b.disabled:
			return
		world.sfx.ui("hover", Sfx.HOVER_DB)
		if b.has_meta("no_zoom"):  # élément d'une carte (MenuGroup) : seuls les titres cliquables grossissent
			return
		b.pivot_offset = Vector2(0.0 if b is Button and b.alignment == HORIZONTAL_ALIGNMENT_LEFT else b.size.x / 2, b.size.y / 2)
		b.create_tween().tween_property(b, "scale", Vector2.ONE * HOVER_SCALE, 0.08))
	b.mouse_exited.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))
	if b.has_meta("break_fn"):
		BreakItem.attach(b, b.get_meta("break_fn"), self)
	else:
		b.pressed.connect(func(): world.sfx.ui("click", -10.0))  # comme au terminal : s'ajoute au son du curseur
