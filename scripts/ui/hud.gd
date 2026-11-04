class_name Hud
extends CanvasLayer
## Interface minimale : réticule, aide contextuelle (touche + action), barre d'outils (1 pioche, 2 aspirateur
## une fois débloqué), fondu au noir. L'inventaire s'affiche sur le grand écran de la salle. Le paramètre « HUD »
## (ou sa touche) cache tout le visuel : barre, réticule, aides.


var player: Player
var hint := ""
var _hint_label := Label.new()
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
	for i in 2:
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(40, 30)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := Icon.new(["pickaxe", "vacuum"][i])
		slot.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bar.add_child(slot)
		slots.append(slot)
	_hint_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_label.offset_top = -46
	_hint_label.offset_bottom = -46
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_font_size_override("font_size", UiKit.size(12))
	_hint_label.add_theme_constant_override("outline_size", 4)
	_hint_label.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_hint_label)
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
	_hint_label.visible = shown
	_hint_label.text = hint if Settings.get_value("hints") else ""
	_cross.visible = shown and Settings.get_value("crosshair")
	slots[1].visible = GameState.vacuum_unlocked()
	if player.tool != _tool:  # styles changés seulement avec l'outil : chaque changement relance la mise en page
		_tool = player.tool
		for i in 2:
			slots[i].add_theme_stylebox_override("panel", _slot_on if _tool == i + 1 else _slot_off)  # PICKAXE = 1, VACUUM = 2


func fade_to(alpha: float, duration: float) -> Tween:
	var t := create_tween()
	t.tween_property(fade, "color:a", alpha, duration)
	return t
