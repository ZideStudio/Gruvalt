class_name BoardSettings
extends RefCounted
## Page Paramètres du grand écran (Board) : onglets en colonne à gauche (général, interface, vidéo, son, touches,
## à propos) et « Retour » en bas ; à droite, le titre de l'onglet puis ses réglages, une ligne chacun, dans une zone
## qui défile à la molette quand ils débordent (barre décollée des lignes). Rien ne dépasse de la zone cadrée : un
## intitulé trop long se coupe d'une ellipse. Touches : une action par ligne, en rouge si deux actions partagent
## la même touche.

const TABS := ["GENERAL", "INTERFACE", "VIDEO", "SOUND", "CONTROLS", "ABOUT"]
const AUTOSAVE := [2, 3, 5, 10, 15, 20]  # minutes entre deux sauvegardes automatiques
const VOLUME := [0.0, 0.05, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 0.8, 0.85, 0.9, 0.95, 1.0]
const ACTIONS := {
	"forward": "FORWARD", "back": "BACKWARD", "left": "LEFT", "right": "RIGHT",
	"jump": "JUMP", "crouch": "CROUCH", "hit": "MAIN_ACTION", "alt": "SECONDARY_ACTION", "grab": "USE_PICK_UP",
	"tool_1": "PICKAXE", "tool_2": "VACUUM", "toggle_hud": "TOGGLE_HUD", "fullscreen": "FULLSCREEN",
}
const CONFLICT := Color(1.0, 0.35, 0.3)
const GRAPHICS := ["MEDIUM", "HIGH", "EPIC"]  # valeurs 0 à 2 du paramètre "graphics" (voir ArtStyle.QUALITY)
const FONT := 20  # intitulés
const SMALL := 17  # commandes


static func build(b: Board, parent: Control) -> void:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	parent.add_child(page)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 140
	side.add_theme_constant_override("separation", 6)
	page.add_child(side)
	for i in TABS.size():
		var on := i == b.settings_tab
		var btn := UiKit.button(side, b.tr(TABS[i]), b._go_tab.bind(i), Vector2(0, 38))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", UiKit.size(FONT))
		btn.add_theme_stylebox_override("normal", UiKit.flat(Color(1, 1, 1, 0.07) if on else Color(0, 0, 0, 0), 3, UiKit.ACCENT, 2 if on else 0))
		btn.add_theme_color_override("font_color", UiKit.TEXT if on else UiKit.DIM)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(push)
	UiKit.button(side, b.tr("BACK"), b._go.bind("menu"), Vector2(0, 38)).add_theme_font_size_override("font_size", UiKit.size(FONT))
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.08)
	line.custom_minimum_size.x = 1
	page.add_child(line)
	var panel := VBoxContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 10)
	page.add_child(panel)
	UiKit.title(panel, b.tr(TABS[b.settings_tab]), 26)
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
	rows.add_theme_constant_override("separation", 6)
	gap.add_child(rows)
	# La page se reconstruit à chaque réglage : on retrouve le défilement une fois la mise en page faite.
	var restore := func():
		if is_instance_valid(scroll):
			scroll.scroll_vertical = b.settings_scroll
	b.get_tree().process_frame.connect(restore, CONNECT_ONE_SHOT)
	scroll.get_v_scroll_bar().value_changed.connect(func(v: float): b.settings_scroll = int(v))
	match TABS[b.settings_tab]:
		"GENERAL":
			var langs := HBoxContainer.new()
			for code in Settings.languages:
				var btn := _small(langs, Settings.languages[code], Settings.set_value.bind("language", code), 104)
				btn.disabled = Settings.get_value("language") == code
			_row(rows, b.tr("LANGUAGE"), langs)
			_row(rows, b.tr("MOUSE_SENSITIVITY"), _slider(b, "sensitivity", range(1, 31).map(func(i): return i / 10.0), "%.1f"))
			_row(rows, b.tr("INVERT_Y"), _toggle(b, "invert_y"))
			_row(rows, b.tr("INVERT_X"), _toggle(b, "invert_x"))
			_row(rows, b.tr("SCROLL_TOOLS"), _toggle(b, "scroll_tools"))
			_row(rows, b.tr("FIELD_OF_VIEW"), _stepper("fov", 5, 60, 100, "%d°"))
			_row(rows, b.tr("AUTOSAVE"), _slider(b, "autosave", AUTOSAVE, b.tr("MINUTES")))
		"INTERFACE":
			_row(rows, b.tr("CROSSHAIR"), _toggle(b, "crosshair"))
			_row(rows, b.tr("HINTS"), _toggle(b, "hints"))
			_row(rows, b.tr("SCREEN_SHAKE"), _toggle(b, "shake"))
			_row(rows, b.tr("HUD"), _toggle(b, "hud"))
		"VIDEO":
			_row(rows, b.tr("FULLSCREEN"), _toggle(b, "fullscreen"))
			_row(rows, b.tr("VSYNC"), _toggle(b, "vsync"))
			var fps := HBoxContainer.new()
			for n in [30, 60, 120, 0]:
				var btn := _small(fps, str(n) if n > 0 else b.tr("UNLIMITED"), Settings.set_value.bind("max_fps", n), 48)
				btn.disabled = int(Settings.get_value("max_fps")) == n
			_row(rows, b.tr("FPS_LIMIT"), fps)
			_row(rows, b.tr("BRIGHTNESS"), _stepper("brightness", 0.1, 0.5, 1.5, "%.1f"))
			# Graphismes : bloqués en mode alpha (aplats, sans effets).
			var quality := HBoxContainer.new()
			var locked: bool = b.world.look.alpha
			for q in GRAPHICS.size():
				var btn := _small(quality, b.tr(GRAPHICS[q]), Settings.set_value.bind("graphics", q), 76)
				btn.disabled = locked or int(Settings.get_value("graphics")) == q
			_row(rows, b.tr("GRAPHICS"), quality)
			if locked:
				UiKit.label(rows, b.tr("LOCKED_IN_ALPHA"), SMALL, UiKit.DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		"SOUND":
			_row(rows, b.tr("MASTER_VOLUME"), _slider(b, "volume", VOLUME, "%d%%", 100.0))
			UiKit.label(rows, b.tr("NO_SOUNDS_YET"), SMALL, UiKit.DIM)
		"CONTROLS":
			var uses := {}  # code -> nombre d'actions qui l'utilisent
			for action in ACTIONS:
				uses[Settings.code(action)] = uses.get(Settings.code(action), 0) + 1
			for action in ACTIONS:
				var text := b.tr("PRESS_A_KEY") if b.listening == action else Settings.key_label(action)
				var key := _small(null, text, b._listen.bind(action), 150)
				if uses[Settings.code(action)] > 1 and b.listening != action:
					for state in ["font_color", "font_hover_color", "font_pressed_color"]:
						key.add_theme_color_override(state, CONFLICT)
				_row(rows, b.tr(ACTIONS[action]), key)
			var reset := _small(rows, b.tr("RESET_CONTROLS"), Settings.set_value.bind("keys", {}), 0)
			reset.size_flags_horizontal = Control.SIZE_SHRINK_END
		_:
			for part in [["GRUVALT", 36, UiKit.ACCENT], [b.tr("CLOSED_ALPHA_DEMO"), 20, UiKit.ACCENT], [b.tr("GAME_BY") % "Zide Studio", 20, UiKit.TEXT],
					[b.tr("VERSION") % ProjectSettings.get_setting("application/config/version", "0.1"), SMALL, UiKit.DIM],
					[b.tr("MADE_WITH_GODOT") % Engine.get_version_info().string, SMALL, UiKit.DIM], [b.tr("ESC_BACK_TO_GAME"), SMALL, UiKit.DIM]]:
				var l := UiKit.title(rows, part[0], part[1]) if part[0] == "GRUVALT" else UiKit.label(rows, part[0], part[1], part[2])
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Ligne de réglage : intitulé à gauche (coupé d'une ellipse s'il manque de place), commande alignée à droite.
static func _row(rows: VBoxContainer, title: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 36
	rows.add_child(row)
	var l := UiKit.label(row, title, FONT, UiKit.DIM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(control)


static func _small(parent: Control, text: String, fn: Callable, width: float) -> Button:
	var btn := UiKit.button(parent, text, fn, Vector2(width, 34)) if parent else Button.new()
	if not parent:
		btn.text = text
		btn.custom_minimum_size = Vector2(width, 34)
		btn.pressed.connect(fn)
	btn.add_theme_font_size_override("font_size", UiKit.size(SMALL))
	return btn


## - valeur + ; scale : facteur d'affichage (0,3 → 30 %).
static func _stepper(key: String, step: float, lo: float, hi: float, fmt: String, scale := 1.0) -> HBoxContainer:
	var box := HBoxContainer.new()
	var v: float = Settings.get_value(key)
	_small(box, "-", Settings.set_value.bind(key, snappedf(clampf(v - step, lo, hi), step)), 36)
	var l := UiKit.label(box, fmt % (v * scale), FONT)
	l.custom_minimum_size.x = 70
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_small(box, "+", Settings.set_value.bind(key, snappedf(clampf(v + step, lo, hi), step)), 36)
	return box


## Curseur sur une liste de valeurs (scale : facteur d'affichage). Tant qu'on le tient, la page ne se reconstruit
## pas (le curseur disparaîtrait sous la souris) : seule sa valeur affichée suit.
static func _slider(b: Board, key: String, options: Array, fmt: String, scale := 1.0) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var slider := HSlider.new()
	slider.max_value = options.size() - 1
	slider.step = 1
	slider.custom_minimum_size = Vector2(130, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v: float = Settings.get_value(key)
	var best := 0
	for i in options.size():
		if absf(options[i] - v) < absf(options[best] - v):
			best = i
	slider.value = best
	box.add_child(slider)
	var l := UiKit.label(box, fmt % (options[best] * scale), FONT)
	l.custom_minimum_size.x = 60
	slider.value_changed.connect(func(i: float):
		l.text = fmt % (options[int(i)] * scale)
		Settings.set_value(key, options[int(i)]))
	slider.drag_started.connect(func(): b.sliding = true)
	slider.drag_ended.connect(func(_moved: bool):
		b.sliding = false
		b._go("settings"))
	return box


static func _toggle(b: Board, key: String) -> Button:
	var on: bool = Settings.get_value(key)
	var btn := Button.new()
	btn.text = b.tr("ON") if on else b.tr("OFF")
	btn.custom_minimum_size = Vector2(110, 34)
	btn.add_theme_font_size_override("font_size", UiKit.size(SMALL))
	btn.add_theme_color_override("font_color", UiKit.ACCENT if on else UiKit.DIM)
	btn.pressed.connect(Settings.set_value.bind(key, not on))
	return btn
