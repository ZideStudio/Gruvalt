class_name MenuModal
extends RefCounted
## Demande de confirmation par-dessus une page du menu (PauseMenu.top) : fond assombri, panneau légèrement de
## travers (comme le décor), titre, texte, puis le refus et l'action, en rouge quand elle retire quelque chose.
## Échap ou clic à côté : refus. La page qui se refait la perd : celle qui l'ouvre garde son état et la rouvre.

const WIDTH := 320.0


## no : refus (ferme et rebâtit la page) ; yes : l'action ; no_text : libellé du refus (« Annuler » par défaut).
static func open(m: PauseMenu, title: String, text: String, yes_text: String, yes: Callable, no: Callable,
		danger := true, no_text := "") -> void:
	var tint := MenuSettings.CONFLICT if danger else UiKit.ACCENT
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	m.top().add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			no.call())
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuTheme.panel(tint, 2, 16))
	panel.rotation = -0.012
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	UiKit.title(col, title, 18, tint)
	var l := UiKit.label(col, text, MenuSettings.FONT, UiKit.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(row)
	var cancel := PauseMenu.item(row, no_text if not no_text.is_empty() else m.tr("CANCEL"), no, MenuSettings.TAB)
	cancel.set_meta("no_zoom", true)
	var ok := PauseMenu.item(row, yes_text, yes, MenuSettings.TAB)
	ok.set_meta("no_zoom", true)
	PauseMenu._tint(ok, tint, tint.lightened(0.25))
	m.dismiss = no
	m.wire(dim)
