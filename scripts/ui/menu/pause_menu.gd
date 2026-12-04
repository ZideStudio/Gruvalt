class_name PauseMenu
extends CanvasLayer
## Menu d'Échap, par-dessus le jeu, mis en pause en solo (pas en réseau : `GameState.online`) ; la musique en cours
## continue selon le paramètre `pause_music` : fond flouté et assombri qui apparaît en fondu, textes
## cliquables (survol : couleur, léger grossissement, son), cernés de noir pour rester lisibles si le fond est clair ;
## une option bloquée est assombrie. Pages : menu (Jouer et sauvegardes ; multijoueur ; paramètres et crédits ;
## sauvegarder et quitter), Sauvegardes (MenuSaves), Multijoueur (MenuGroup), Paramètres (MenuSettings), Crédits
## (MenuCredits). Au lancement, la partie reste en pause derrière le
## menu tant qu'on ne l'a pas quitté (la montée de l'ascenseur ne se joue pas sans le joueur).

const FADE := 0.25
const GROUP_GAP := 14.0  ## écart entre deux groupes d'entrées du menu
const HOVER_SCALE := 1.06
const OFF := Color(0.36, 0.37, 0.39)  # option bloquée
const PLAY := Color(1.0, 0.84, 0.42)  # doré
const PLAY_HOVER := Color(1.0, 0.93, 0.66)
const PLAY_SHADOW := Color(0.72, 0.46, 0.08, 0.9)
const QUIT := Color(0.95, 0.6, 0.56)  # légèrement rouge
const QUIT_HOVER := Color(1.0, 0.4, 0.34)
const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	float lod = 3.0 * amount;
	vec2 px = SCREEN_PIXEL_SIZE * 5.0 * amount;
	vec3 c = textureLod(screen_tex, SCREEN_UV, lod).rgb * 0.4;
	c += textureLod(screen_tex, SCREEN_UV + vec2(px.x, px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV + vec2(px.x, -px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV - px, lod).rgb * 0.15;
	// Assombri, et plus encore à gauche, sous les textes : un fond clair ne les noie pas.
	float dark = mix(0.28, 0.5, smoothstep(0.1, 0.8, UV.x));
	COLOR = vec4(c * mix(1.0, dark, amount), 1.0);
}
"""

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
var leaving := Callable()  # sortie de l'onglet Touches qui attend confirmation (conflit restant, MenuKeys)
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
	sh.code = BLUR_SHADER
	_mat.shader = sh
	_bg.material = _mat
	add_child(_bg)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = _theme()
	_root.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # les textes passent déjà par tr()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cursor)
	Settings.changed.connect(func():
		if _paused:
			_hold_music()
		if is_open and not sliding:
			_go(page))
	MenuGroup.watch(self)


## hold : pause même en réseau, jusqu'à la fermeture (lancement du jeu).
func open(hold := false) -> void:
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
	leaving = Callable()
	_show("menu")
	visible = true
	_fade_to(1.0)


func close() -> void:
	if not is_open:
		return
	is_open = false
	listening = ""
	renaming = 0
	confirm = 0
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


## Musique en cours (salle, boss, événement, ascenseur) gardée pendant la pause, selon le paramètre.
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
	if not (e is InputEventKey or button) or not e.is_pressed() or e.is_echo():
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
	for c in _root.get_children():
		c.free()
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40 if p == "menu" else 28)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	match p:
		"menu":
			_main(margin)
		"saves":
			MenuSaves.build(self, margin)
		"group":
			MenuGroup.build(self, margin)
		"credits":
			MenuCredits.build(self, margin)
		_:
			MenuSettings.build(self, margin)
	for b in _root.find_children("*", "BaseButton", true, false):
		_wire(b)


func _main(parent: Control) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	parent.add_child(column)
	column.add_child(_push())
	UiKit.logo(column, "GRUVALT", 52)
	UiKit.label(column, tr("CLOSED_ALPHA_DEMO") + "  ·  Zide Studio", 13, UiKit.DIM)
	column.add_child(_gap(18))
	# Trois groupes espacés : jouer et sauvegardes ; multijoueur ; paramètres et crédits. Puis, tout en bas, à l'écart :
	# sauvegarder et quitter.
	_shadow(_tint(item(column, tr("PLAY"), close, 22, true), PLAY, PLAY_HOVER), PLAY_SHADOW, 22)
	item(column, tr("SAVES"), _go_saves, 22, true)
	column.add_child(_gap(GROUP_GAP))
	var players := Net.members().size() if Net.social() else 0  # seul dans sa partie hébergée : rien à dire
	item(column, tr("MULTIPLAYER") + ("  ·  " + tr("NET_PLAYERS_SHORT") % players if players > 0 else ""), _go.bind("group"), 22, true)
	column.add_child(_gap(GROUP_GAP))
	item(column, tr("SETTINGS"), _go.bind("settings"), 22, true)
	item(column, tr("CREDITS"), _go.bind("credits"), 22, true)
	column.add_child(_push())
	_tint(item(column, tr("SAVE_AND_QUIT"), _quit, 22, true), QUIT, QUIT_HOVER)


func _quit() -> void:
	GameState.save_game()
	get_tree().quit()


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


## Textes sans fond, cernés de noir ; survol orangé, option bloquée assombrie. Curseurs et barres discrets.
static func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = UiKit.TEXT_FONT
	t.default_font_size = UiKit.size(18)
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		t.set_stylebox(s, "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", UiKit.TEXT)
	t.set_color("font_hover_color", "Button", UiKit.ACCENT)
	t.set_color("font_pressed_color", "Button", UiKit.ACCENT.lightened(0.3))
	t.set_color("font_hover_pressed_color", "Button", UiKit.ACCENT.lightened(0.3))
	t.set_color("font_disabled_color", "Button", OFF)
	MenuSettings.style(t)
	for type in ["Button", "Label"]:
		t.set_color("font_outline_color", type, Color(0, 0, 0, 0.85))
		t.set_constant("outline_size", type, 4)
	var line := UiKit.flat(Color(1, 1, 1, 0.25), 2)
	line.content_margin_top = 2
	line.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", line)
	t.set_stylebox("grabber_area", "HSlider", UiKit.flat(UiKit.ACCENT, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", UiKit.flat(UiKit.ACCENT.lightened(0.2), 2))
	var bar := UiKit.flat(Color(1, 1, 1, 0.06), 2)
	bar.set_content_margin_all(2)
	t.set_stylebox("scroll", "VScrollBar", bar)
	for s in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(s, "VScrollBar", UiKit.flat(Color(1, 1, 1, 0.35 if s == "grabber" else 0.55), 2))
	return t
