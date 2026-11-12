class_name Hud
extends CanvasLayer
## Interface minimale : réticule, aide contextuelle (touche + action), barre d'outils (1 pioche, 2 seau, 3 aspirateur,
## une fois débloqués), fondu au noir. L'inventaire s'affiche sur le grand écran de la salle. Le paramètre « HUD »
## (ou sa touche) cache tout le visuel : barre, réticule, aides.


var player: Player
var hint := ""
var _hint_row := HBoxContainer.new()  # aide : son texte, coupé par le billet là où il porte « {bill} »
var _hint_label := Label.new()
var _hint_tail := Label.new()
var _hint_bill: Icon
var _hint_text := ""
var _cross := ColorRect.new()
var fade := ColorRect.new()
var slots: Array[Panel] = []
var _bar := HBoxContainer.new()
var _tool := -1  # outil dont les cases sont dessinées
var _slot_on := StyleBoxFlat.new()
var _slot_off := StyleBoxFlat.new()


func _ready() -> void:
	# Barre d'outils en bas au centre.
	_slot_off.bg_color = Color(0, 0, 0, 0.45)
	_slot_off.border_color = Color(1, 1, 1, 0.25)
	_slot_off.set_border_width_all(1)
	_slot_on = _slot_off.duplicate()
	_slot_on.border_color = Color(1, 1, 1, 0.9)
	_slot_on.set_border_width_all(2)
	var bar := _bar
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_top = -8
	bar.offset_bottom = -8
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	for i in 3:
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(40, 30)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := Icon.new(["pickaxe", "bucket", "vacuum"][i])
		slot.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bar.add_child(slot)
		slots.append(slot)
	_hint_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_row.offset_top = -46
	_hint_row.offset_bottom = -46
	_hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_row.add_theme_constant_override("separation", 4)
	add_child(_hint_row)
	for l in [_hint_label, _hint_tail]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", UiKit.size(12))
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint_row.add_child(_hint_label)
	_hint_bill = UiKit.icon(_hint_row, "bill", 20)
	_hint_bill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hint_bill.visible = false
	_hint_row.add_child(_hint_tail)
	_cross.color = Color(1, 1, 1, 0.8)
	_cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cross.offset_left = -1
	_cross.offset_top = -1
	_cross.offset_right = 1
	_cross.offset_bottom = 1
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cross)
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)


func _process(_delta: float) -> void:
	var shown: bool = Settings.get_value("hud")
	_bar.visible = shown
	_hint_row.visible = shown
	var text := hint if Settings.get_value("hints") else ""
	if text != _hint_text:
		_hint_text = text
		var parts := text.split("{bill}", true, 1)
		_hint_label.text = parts[0]
		_hint_tail.text = parts[1] if parts.size() > 1 else ""
		_hint_bill.visible = parts.size() > 1
	_cross.visible = shown and Settings.get_value("crosshair")
	slots[1].visible = GameState.bucket_unlocked()
	slots[2].visible = GameState.vacuum_unlocked()
	if player.tool != _tool:  # styles changés seulement avec l'outil : chaque changement relance la mise en page
		_tool = player.tool
		for i in 3:
			slots[i].add_theme_stylebox_override("panel", _slot_on if _tool == i + 1 else _slot_off)  # PICKAXE = 1, BUCKET = 2, VACUUM = 3


func fade_to(alpha: float, duration: float) -> Tween:
	var t := create_tween()
	t.tween_property(fade, "color:a", alpha, duration)
	return t
