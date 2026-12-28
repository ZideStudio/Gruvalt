class_name MenuKeys
extends RefCounted
## Onglet Touches des paramètres (MenuSettings) : les actions par sections (déplacements, actions, emplacements,
## interface et social), une par ligne, sa touche à droite (icône pour un bouton de souris), en rouge si elle est
## prise ailleurs (Settings.conflicts). Quitter l'onglet (autre onglet, Retour, Échap) tant qu'un conflit reste demande
## confirmation (MenuModal) : la sortie attend dans PauseMenu.leaving. Réinitialiser aussi (PauseMenu.resetting).

const SECTIONS := {
	"KEYS_MOVEMENT": {"forward": "FORWARD", "back": "BACKWARD", "left": "LEFT", "right": "RIGHT", "jump": "JUMP", "crouch": "CROUCH"},
	"KEYS_ACTIONS": {"hit": "MAIN_ACTION", "alt": "SECONDARY_ACTION", "grab": "USE_PICK_UP", "throw": "THROW_TOOL", "inspect": "INSPECT_TOOL"},
	"KEYS_SLOTS": {"tool_1": "SLOT_1", "tool_2": "SLOT_2", "tool_3": "SLOT_3", "tool_4": "SLOT_4", "tool_5": "SLOT_5", "tool_6": "SLOT_6", "tool_7": "SLOT_7"},
	"KEYS_SOCIAL": {"inventory": "INVENTORY", "emote": "EMOTE", "chat": "CHAT", "toggle_hud": "TOGGLE_HUD", "fullscreen": "FULLSCREEN"},
}
const MOUSE := 22  # icône d'un bouton de souris


static func build(m: PauseMenu, rows: VBoxContainer) -> void:
	var clash := Settings.conflicts()
	if not clash.is_empty():
		MenuSettings._note(rows, m.tr("KEYS_CONFLICT_NOTE"), MenuSettings.CONFLICT)
	for section: String in SECTIONS:
		MenuSettings.section(rows, m.tr(section))
		for action: String in SECTIONS[section]:
			_line(m, rows, action, SECTIONS[section][action], clash)
	rows.add_child(PauseMenu._gap(6))
	var reset := PauseMenu.item(rows, m.tr("RESET_CONTROLS"), func():
		m.listening = ""
		m.resetting = true
		m._go("settings"), MenuSettings.SMALL)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset.disabled = (Settings.get_value("keys") as Dictionary).is_empty()  # rien à défaire


## Une action : son nom, sa touche (cliquer pour la changer).
static func _line(m: PauseMenu, rows: VBoxContainer, action: String, title: String, clash: Dictionary) -> void:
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
	MenuSettings._row(rows, m.tr(title), key)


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
static func overlay(m: PauseMenu) -> void:
	var names := PackedStringArray()
	for section: String in SECTIONS:
		for action: String in SECTIONS[section]:
			if Settings.conflicts().has(action):
				names.append(m.tr(SECTIONS[section][action]))
	var go := func() -> void:
		var then := m.leaving
		m.leaving = Callable()
		then.call()
	MenuModal.open(m, m.tr("KEYS_CONFLICT_TITLE"), m.tr("KEYS_CONFLICT_LEAVE") % ", ".join(names), m.tr("KEYS_LEAVE_ANYWAY"),
		go, leave.bind(m, Callable()), true, m.tr("KEYS_STAY"))


## Demande par-dessus la page avant de rendre toutes les touches par défaut ; la page la rouvre tant que resetting.
static func ask_reset(m: PauseMenu) -> void:
	var no := func() -> void:
		m.resetting = false
		m._go("settings")
	var yes := func() -> void:
		m.resetting = false
		Settings.set_value("keys", {})
		m._go("settings")
	MenuModal.open(m, m.tr("RESET_CONTROLS_TITLE"), m.tr("RESET_CONTROLS_TEXT"), m.tr("RESET"), yes, no)
