class_name MenuSelect
extends RefCounted
## Liste déroulante du menu (PauseMenu), à la place d'OptionButton (sa liste est une fenêtre, dessinée par-dessus la
## pioche du curseur) : un bouton à la valeur en cours, chevron à droite ; au clic, la liste s'ouvre dans le menu
## (PauseMenu.top) sous le bouton, au-dessus s'il manque de place : une ligne par option, éclairée au survol, sa case
## radio en pixels (vide : bord clair ; survolée : bord orange ; choisie : pleine). Clic à côté ou Échap : fermée.

const WIDTH := 150.0
const ROW := 18.0
const PAD := 22  ## marge gauche du texte d'une ligne (case radio devant)


## pick reçoit l'indice choisi, seulement s'il change.
static func make(m: PauseMenu, labels: Array, index: int, pick: Callable, font := MenuSettings.SMALL) -> Button:
	var b := PauseMenu.item(null, str(labels[index]) if index >= 0 and index < labels.size() else "", Callable(), font)
	b.set_meta("no_zoom", true)
	b.custom_minimum_size.x = WIDTH
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var box := UiKit.flat(Color(1, 1, 1, 0.06), 0, Color(1, 1, 1, 0.14))
	box.set_border_width_all(1)
	box.content_margin_left = 8
	box.content_margin_right = 18
	var lit := box.duplicate() as StyleBoxFlat
	lit.bg_color = Color(1, 1, 1, 0.12)
	lit.border_color = UiKit.ACCENT
	for s in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, box)
	for s in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, lit)
	PauseMenu._tint(b, UiKit.ACCENT, UiKit.ACCENT.lightened(0.25))
	var chevron := Chevron.new()
	b.add_child(chevron)
	chevron.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	chevron.offset_left = -16
	b.pressed.connect(_open.bind(m, b, labels, index, pick, font))
	return b


static func _open(m: PauseMenu, b: Button, labels: Array, index: int, pick: Callable, font: int) -> void:
	var catcher := Control.new()  # clic à côté : fermée
	m.top().add_child(catcher)
	catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var list := PanelContainer.new()
	list.add_theme_stylebox_override("panel", MenuTheme.panel(MenuTheme.EDGE, 1, 3))
	m.top().add_child(list)
	var close := func() -> void:
		catcher.queue_free()
		list.queue_free()
		m.dismiss = Callable()
	catcher.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close.call())
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	list.add_child(col)
	var lit := UiKit.flat(Color(1, 1, 1, 0.1), 0)
	lit.content_margin_left = PAD
	var flat := StyleBoxEmpty.new()
	flat.content_margin_left = PAD
	flat.content_margin_right = 10
	for i in labels.size():
		var row := PauseMenu.item(col, str(labels[i]), func() -> void:
			close.call()
			if i != index:
				pick.call(i), font)
		row.set_meta("no_zoom", true)
		row.custom_minimum_size = Vector2(b.size.x, ROW)
		row.size_flags_horizontal = Control.SIZE_FILL
		for s in ["normal", "focus", "disabled"]:
			row.add_theme_stylebox_override(s, flat)
		for s in ["hover", "pressed", "hover_pressed"]:
			row.add_theme_stylebox_override(s, lit)
		if i == index:
			row.add_theme_color_override("font_color", UiKit.ACCENT)
		var radio := Radio.new()
		radio.on = i == index
		row.add_child(radio)
		radio.position = Vector2(8, (ROW - Radio.SIDE) / 2)
		row.mouse_entered.connect(radio.queue_redraw)
		row.mouse_exited.connect(radio.queue_redraw)
	list.size = list.get_combined_minimum_size()
	var r := b.get_global_rect()
	var y := r.end.y + 2
	if y + list.size.y > m.top().size.y - 4:
		y = r.position.y - list.size.y - 2
	list.position = Vector2(clampf(r.position.x, 4, m.top().size.x - list.size.x - 4), y)
	m.dismiss = close
	m.wire(list)


## Case radio en pixels : carré de SIDE px, bord clair (orange au survol de sa ligne), plein d'orange si choisie.
class Radio extends Control:
	const SIDE := 8.0
	var on := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2.ONE * SIDE

	func _draw() -> void:
		var hot: bool = get_parent() is BaseButton and (get_parent() as BaseButton).is_hovered()
		var edge := UiKit.ACCENT if hot or on else Color(1, 1, 1, 0.6)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(Vector2.ZERO, size), edge, false, 1.0)
		if on:
			draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), UiKit.ACCENT)


## Chevron en pixels du bouton fermé, pointe en bas.
class Chevron extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(size.x / 2 - 2, size.y / 2 - 1).floor()
		for i in 3:
			draw_rect(Rect2(c + Vector2(i - 2, i - 1), Vector2(5 - i * 2 + 2, 1)), UiKit.ACCENT)
