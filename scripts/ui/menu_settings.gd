class_name MenuSettings
extends RefCounted
## Page Paramètres du menu (PauseMenu) : onglets en colonne à gauche (général, interface, vidéo, son, touches, à
## propos) et « Retour » en bas ; à droite, le titre de l'onglet puis ses réglages, une ligne chacun, dans une zone
## qui défile à la molette quand ils débordent. Tout est texte cliquable : le choix en cours en orange. Touches : une
## action par ligne, en rouge si deux actions partagent la même touche.

const TABS := ["GENERAL", "INTERFACE", "VIDEO", "SOUND", "CONTROLS", "ABOUT"]
const AUTOSAVE := [2, 3, 5, 10, 15, 20]  # minutes entre deux sauvegardes automatiques
const VOLUME := [0.0, 0.05, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 0.8, 0.85, 0.9, 0.95, 1.0]
const ACTIONS := {
	"forward": "FORWARD", "back": "BACKWARD", "left": "LEFT", "right": "RIGHT",
	"jump": "JUMP", "crouch": "CROUCH", "hit": "MAIN_ACTION", "alt": "SECONDARY_ACTION", "grab": "USE_PICK_UP",
	"tool_1": "SLOT_1", "tool_2": "SLOT_2", "tool_3": "SLOT_3", "inventory": "INVENTORY", "toggle_hud": "TOGGLE_HUD", "fullscreen": "FULLSCREEN",
}
const CONFLICT := Color(1.0, 0.35, 0.3)
const WINDOW := ["WINDOWED", "BORDERLESS_FULLSCREEN", "EXCLUSIVE_FULLSCREEN"]  # Settings.WINDOW_MODES
const GRAPHICS := ["MEDIUM", "HIGH", "EPIC"]  # valeurs 0 à 2 du paramètre "graphics" (voir ArtStyle.QUALITY)
const FONT := 14  # intitulés
const SMALL := 13  # commandes
const TAB := 16  # onglets et « Retour »


static func build(m: PauseMenu, parent: Control) -> void:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", 18)
	parent.add_child(page)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 130
	side.add_theme_constant_override("separation", 0)
	page.add_child(side)
	UiKit.title(side, m.tr("SETTINGS"), 26)
	side.add_child(PauseMenu._gap(8))
	for i in TABS.size():
		var tab := PauseMenu.item(side, m.tr(TABS[i]), m._go_tab.bind(i), TAB)
		if i == m.settings_tab:
			tab.add_theme_color_override("font_color", UiKit.ACCENT)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(push)
	PauseMenu.item(side, m.tr("BACK"), m._go.bind("menu"), TAB)
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.1)
	line.custom_minimum_size.x = 1
	page.add_child(line)
	var panel := VBoxContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 8)
	page.add_child(panel)
	UiKit.title(panel, m.tr(TABS[m.settings_tab]), 22)
	UiKit.rule(panel)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var gap := MarginContainer.new()  # écart entre les lignes et la barre de défilement
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.add_theme_constant_override("margin_right", 14)
	scroll.add_child(gap)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 2)
	gap.add_child(rows)
	# La page se reconstruit à chaque réglage : on retrouve le défilement une fois la mise en page faite.
	var restore := func():
		if is_instance_valid(scroll):
			scroll.scroll_vertical = m.settings_scroll
	m.get_tree().process_frame.connect(restore, CONNECT_ONE_SHOT)
	scroll.get_v_scroll_bar().value_changed.connect(func(v: float): m.settings_scroll = int(v))
	match TABS[m.settings_tab]:
		"GENERAL":
			var codes := Settings.languages.keys()
			_row(rows, m.tr("LANGUAGE"), _selector(Settings.languages.values(), codes.find(Settings.get_value("language")),
					func(i: int): Settings.set_value("language", codes[i])))
			_row(rows, m.tr("MOUSE_SENSITIVITY"), _slider(m, "sensitivity", range(1, 31).map(func(i): return i / 10.0), "%.1f"))
			_row(rows, m.tr("INVERT_Y"), _toggle(m, "invert_y"))
			_row(rows, m.tr("INVERT_X"), _toggle(m, "invert_x"))
			_row(rows, m.tr("SCROLL_TOOLS"), _toggle(m, "scroll_tools"))
			_row(rows, m.tr("FIELD_OF_VIEW"), _stepper("fov", 5, 60, 100, "%d°"))
			_row(rows, m.tr("AUTOSAVE"), _slider(m, "autosave", AUTOSAVE, m.tr("MINUTES")))
			_row(rows, m.tr("DISCORD"), _toggle(m, "discord"))
		"INTERFACE":
			_row(rows, m.tr("CROSSHAIR"), _toggle(m, "crosshair"))
			_row(rows, m.tr("HINTS"), _toggle(m, "hints"))
			_row(rows, m.tr("SCREEN_SHAKE"), _toggle(m, "shake"))
			_row(rows, m.tr("HUD"), _toggle(m, "hud"))
		"VIDEO":
			_row(rows, m.tr("DISPLAY_MODE"), _selector(WINDOW.map(m.tr), Settings.window(), Settings.set_window))
			_row(rows, m.tr("VSYNC"), _toggle(m, "vsync"))
			var fps := _choices()
			for n in [30, 60, 120, 0]:
				_choice(fps, str(n) if n > 0 else m.tr("UNLIMITED"), "max_fps", n)
			_row(rows, m.tr("FPS_LIMIT"), fps)
			_row(rows, m.tr("BRIGHTNESS"), _stepper("brightness", 0.1, 0.5, 1.5, "%.1f"))
			var quality := _choices()
			for q in GRAPHICS.size():
				_choice(quality, m.tr(GRAPHICS[q]), "graphics", q)
			_row(rows, m.tr("GRAPHICS"), quality)
			_row(rows, m.tr("CHROMATIC_ABERRATION"), _toggle(m, "aberration"))
		"SOUND":
			_row(rows, m.tr("MASTER_VOLUME"), _slider(m, "volume", VOLUME, "%d%%", 100.0))
			_row(rows, m.tr("MUSIC_VOLUME"), _slider(m, "music", VOLUME, "%d%%", 100.0))
			_row(rows, m.tr("BACKGROUND_AUDIO"), _toggle(m, "background_audio"))
			_row(rows, m.tr("PAUSE_MUSIC"), _toggle(m, "pause_music"))
		"CONTROLS":
			var uses := {}  # code -> nombre d'actions qui l'utilisent
			for action in ACTIONS:
				uses[Settings.code(action)] = uses.get(Settings.code(action), 0) + 1
			for action in ACTIONS:
				var text := m.tr("PRESS_A_KEY") if m.listening == action else Settings.key_label(action)
				var key := PauseMenu.item(null, text, m._listen.bind(action), SMALL)
				if m.listening == action:
					key.add_theme_color_override("font_color", UiKit.ACCENT)
				elif uses[Settings.code(action)] > 1:
					key.add_theme_color_override("font_color", CONFLICT)
				_row(rows, m.tr(ACTIONS[action]), key)
			var reset := PauseMenu.item(rows, m.tr("RESET_CONTROLS"), Settings.set_value.bind("keys", {}), SMALL)
			reset.size_flags_horizontal = Control.SIZE_SHRINK_END
		_:
			for part in [["GRUVALT", 36, UiKit.ACCENT], [m.tr("CLOSED_ALPHA_DEMO"), FONT, UiKit.ACCENT], [m.tr("GAME_BY") % "Zide Studio", FONT, UiKit.TEXT],
					[m.tr("VERSION") % ProjectSettings.get_setting("application/config/version", "0.1"), SMALL, UiKit.DIM],
					[m.tr("MADE_WITH_GODOT") % Engine.get_version_info().string, SMALL, UiKit.DIM], [m.tr("ESC_BACK_TO_GAME"), SMALL, UiKit.DIM]]:
				var l := UiKit.title(rows, part[0], part[1]) if part[0] == "GRUVALT" else UiKit.label(rows, part[0], part[1], part[2])
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Ligne de réglage : intitulé à gauche (coupé d'une ellipse s'il manque de place), commande alignée à droite.
static func _row(rows: VBoxContainer, title: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 24
	rows.add_child(row)
	var l := UiKit.label(row, title, FONT, UiKit.DIM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(control)


static func _choices() -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	return box


## Une valeur parmi d'autres : en orange si c'est la valeur en cours.
static func _choice(box: HBoxContainer, text: String, key: String, value: Variant) -> void:
	var b := PauseMenu.item(box, text, Settings.set_value.bind(key, value), SMALL)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cur: Variant = Settings.get_value(key)
	# Relus du JSON, les nombres sont des flottants (60.0) : comparer en texte ne les reconnaissait pas.
	var numbers := typeof(cur) in [TYPE_INT, TYPE_FLOAT] and typeof(value) in [TYPE_INT, TYPE_FLOAT]
	if is_equal_approx(float(cur), float(value)) if numbers else str(cur) == str(value):
		b.add_theme_color_override("font_color", UiKit.ACCENT)


## Liste déroulante : la valeur en cours, toutes les options au clic ; pick reçoit l'indice choisi.
static func _selector(labels: Array, index: int, pick: Callable) -> OptionButton:
	var b := OptionButton.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 190
	b.add_theme_font_size_override("font_size", UiKit.size(SMALL))
	b.add_theme_color_override("font_color", UiKit.ACCENT)
	for l in labels:
		b.add_item(l)
	b.select(index)
	b.get_popup().add_theme_font_size_override("font_size", UiKit.size(SMALL))
	b.item_selected.connect(func(i: int):
		if i != index:
			pick.call(i))
	return b


## Listes déroulantes (_selector), dans le thème du menu : le bouton comme un texte, la liste sur un panneau sombre.
static func style(t: Theme) -> void:
	var box := UiKit.flat(Color(1, 1, 1, 0.06), 3)
	box.content_margin_left = 8
	for st in ["normal", "pressed", "disabled", "focus"]:
		t.set_stylebox(st, "OptionButton", box)
	var lit := UiKit.flat(Color(1, 1, 1, 0.12), 3)
	lit.content_margin_left = 8
	t.set_stylebox("hover", "OptionButton", lit)
	t.set_stylebox("hover_pressed", "OptionButton", lit)
	t.set_color("font_hover_color", "OptionButton", UiKit.ACCENT.lightened(0.2))
	t.set_color("font_pressed_color", "OptionButton", UiKit.ACCENT.lightened(0.2))
	var list := UiKit.flat(UiKit.PANEL, 4, Color(1, 1, 1, 0.12))
	list.set_border_width_all(1)
	list.set_content_margin_all(6)
	t.set_stylebox("panel", "PopupMenu", list)
	t.set_stylebox("hover", "PopupMenu", UiKit.flat(Color(1, 1, 1, 0.08), 3))
	t.set_color("font_color", "PopupMenu", UiKit.TEXT)
	t.set_color("font_hover_color", "PopupMenu", UiKit.ACCENT)
	t.set_constant("v_separation", "PopupMenu", 6)


## - valeur + ; scale : facteur d'affichage (0,3 → 30 %).
static func _stepper(key: String, step: float, lo: float, hi: float, fmt: String, scale := 1.0) -> HBoxContainer:
	var box := HBoxContainer.new()
	var v: float = Settings.get_value(key)
	PauseMenu.item(box, "-", Settings.set_value.bind(key, snappedf(clampf(v - step, lo, hi), step)), FONT + 4).disabled = v - step < lo - 0.0001
	var l := UiKit.label(box, fmt % (v * scale), FONT)
	l.custom_minimum_size.x = 48
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PauseMenu.item(box, "+", Settings.set_value.bind(key, snappedf(clampf(v + step, lo, hi), step)), FONT + 4).disabled = v + step > hi + 0.0001
	return box


## Curseur sur une liste de valeurs (scale : facteur d'affichage). Tant qu'on le tient, la page ne se reconstruit
## pas (le curseur disparaîtrait sous la souris) : seule sa valeur affichée suit.
static func _slider(m: PauseMenu, key: String, options: Array, fmt: String, scale := 1.0) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var slider := HSlider.new()
	slider.max_value = options.size() - 1
	slider.step = 1
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(110, 16)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v: float = Settings.get_value(key)
	var best := 0
	for i in options.size():
		if absf(options[i] - v) < absf(options[best] - v):
			best = i
	slider.value = best
	box.add_child(slider)
	var l := UiKit.label(box, fmt % (options[best] * scale), FONT)
	l.custom_minimum_size.x = 44
	slider.value_changed.connect(func(i: float):
		l.text = fmt % (options[int(i)] * scale)
		Settings.set_value(key, options[int(i)]))
	slider.drag_started.connect(func(): m.sliding = true)
	slider.drag_ended.connect(func(_moved: bool):
		m.sliding = false
		m._go("settings"))
	return box


static func _toggle(m: PauseMenu, key: String) -> Button:
	var on: bool = Settings.get_value(key)
	var b := PauseMenu.item(null, m.tr("ON") if on else m.tr("OFF"), Settings.set_value.bind(key, not on), SMALL)
	b.add_theme_color_override("font_color", UiKit.ACCENT if on else UiKit.DIM)
	return b
