class_name MenuKeys
extends RefCounted
## Onglet Touches des paramètres (MenuSettings) : une action par ligne, sa touche à droite (icône pour un bouton de
## souris), en rouge si elle est prise ailleurs (Settings.conflicts). Quitter l'onglet (autre onglet, Retour, Échap)
## tant qu'un conflit reste demande confirmation : la sortie attend dans PauseMenu.leaving.

const ACTIONS := {
	"forward": "FORWARD", "back": "BACKWARD", "left": "LEFT", "right": "RIGHT",
	"jump": "JUMP", "crouch": "CROUCH", "hit": "MAIN_ACTION", "alt": "SECONDARY_ACTION", "grab": "USE_PICK_UP",
	"tool_1": "SLOT_1", "tool_2": "SLOT_2", "tool_3": "SLOT_3", "throw": "THROW_TOOL", "inspect": "INSPECT_TOOL", "emote": "EMOTE",
	"tool_4": "SLOT_4", "tool_5": "SLOT_5", "tool_6": "SLOT_6", "inventory": "INVENTORY", "chat": "CHAT", "toggle_hud": "TOGGLE_HUD", "fullscreen": "FULLSCREEN",
}
const MOUSE := 22  # icône d'un bouton de souris


static func build(m: PauseMenu, rows: VBoxContainer) -> void:
	var clash := Settings.conflicts()
	if not clash.is_empty():
		MenuSettings._note(rows, m.tr("KEYS_CONFLICT_NOTE"), MenuSettings.CONFLICT)
	for action: String in ACTIONS:
		var listening := m.listening == action
		var button := 0 if listening else Settings.mouse_button(action)
		var text := m.tr("PRESS_A_KEY") if listening else ("" if button else Settings.key_label(action))
		var key := PauseMenu.item(null, text, m._listen.bind(action), MenuSettings.SMALL)
		if listening:
			key.add_theme_color_override("font_color", UiKit.ACCENT)
		elif clash.has(action):
			key.add_theme_color_override("font_color", MenuSettings.CONFLICT)
		if button:
			key.custom_minimum_size = Vector2(MOUSE + 4, MOUSE + 2)
			var icon := UiKit.icon(key, "mouse_%d" % button, MOUSE)
			icon.position = Vector2(2, 1)
			if clash.has(action):
				icon.modulate = Color(1, 0.45, 0.4)
		MenuSettings._row(rows, m.tr(ACTIONS[action]), key)
	var reset := PauseMenu.item(rows, m.tr("RESET_CONTROLS"), Settings.set_value.bind("keys", {}), MenuSettings.SMALL)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_END


## Sort de la page ou de l'onglet par then, sauf depuis l'onglet Touches avec un conflit : la demande s'affiche
## d'abord. Échap pendant la demande la referme (on reste).
static func leave(m: PauseMenu, then: Callable) -> void:
	if m.leaving.is_valid():
		m.leaving = Callable()
		m._go("settings")
	elif m.page == "settings" and MenuSettings.TABS[m.settings_tab] == "CONTROLS" and not Settings.conflicts().is_empty():
		m.listening = ""
		m.leaving = then
		m._go("settings")
	else:
		then.call()


## Demande par-dessus la page : les actions en conflit, « Rester » ou « Quitter quand même ».
static func overlay(m: PauseMenu, root: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := UiKit.flat(Color(0.07, 0.075, 0.09, 0.97), 0, MenuSettings.CONFLICT)
	style.set_border_width_all(2)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	panel.rotation = -0.01  # légèrement de travers, comme le reste du décor
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	UiKit.title(col, m.tr("KEYS_CONFLICT_TITLE"), 20, MenuSettings.CONFLICT)
	var names := PackedStringArray()
	for action: String in ACTIONS:
		if Settings.conflicts().has(action):
			names.append(m.tr(ACTIONS[action]))
	var text := UiKit.label(col, m.tr("KEYS_CONFLICT_LEAVE") % ", ".join(names), MenuSettings.FONT, UiKit.TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 380
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(row)
	var stay := PauseMenu.item(row, m.tr("KEYS_STAY"), leave.bind(m, Callable()), MenuSettings.TAB)
	stay.add_theme_color_override("font_color", UiKit.ACCENT)
	var go := PauseMenu.item(row, m.tr("KEYS_LEAVE_ANYWAY"), func():
		var then := m.leaving
		m.leaving = Callable()
		then.call(), MenuSettings.TAB)
	go.add_theme_color_override("font_color", MenuSettings.CONFLICT)
