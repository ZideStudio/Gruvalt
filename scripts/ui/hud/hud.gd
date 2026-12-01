class_name Hud
extends CanvasLayer
## Interface minimale : réticule, aide contextuelle (touche + action), barre d'outils (ToolBar : les outils débloqués,
## dans l'ordre de l'inventaire), panneau d'information en haut à droite (InfoPanel) et repère de l'objectif
## (InfoMarker), fondu au noir. L'inventaire s'affiche sur le grand écran de la salle. Le paramètre « HUD » (ou sa
## touche) cache tout le visuel : barre, réticule, aides, informations.


var player: Player
var hint := ""
var _hint_row := HBoxContainer.new()  # aide : son texte, coupé par le billet là où il porte « {bill} »
var _hint_label := Label.new()
var _hint_tail := Label.new()
var _hint_bill: Icon
var _hint_text := ""
var _cross := ColorRect.new()
var fade := ColorRect.new()
var _bar := ToolBar.new()
var info := InfoPanel.new()
var marker := InfoMarker.new()
var cue := InfoMarker.new()  # même repère, pour une épreuve ou un boss : la note à regarder, la face à frapper
var delivery := InfoMarker.new()  # même repère, ambre : la livraison ouverte (Dispenser)
var charge := ThrowCharge.new()  # arc de charge du lancer d'outil, autour du réticule (ToolThrow)
var screen_view := false  # devant un écran (Terminal) : seul le panneau d'information reste


func _ready() -> void:
	# Barre d'outils en bas au centre (point d'ancrage : ToolBar se place autour).
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.offset_top = -4
	_bar.offset_bottom = -4
	add_child(_bar)
	_hint_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_row.offset_top = -62
	_hint_row.offset_bottom = -62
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
	add_child(charge)
	add_child(Chat.new())  # chat du groupe (multijoueur), sous le fondu au noir
	info.world = player.world
	add_child(info)
	marker.player = player
	add_child(marker)  # repères par-dessus le panneau d'information, quand ils glissent au bord droit
	cue.player = player
	add_child(cue)
	delivery.player = player
	delivery.color = Dispenser.AMBER
	add_child(delivery)
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)


## Repère ambre sur un outil livré (Dispenser), jusqu'à ce qu'on le ramasse ou au plus time s.
func mark_item(it: ToolItem, time: float) -> void:
	var m := InfoMarker.new()
	m.player = player
	m.color = Dispenser.AMBER
	add_child(m)
	move_child(m, fade.get_index())  # sous le fondu au noir, comme les autres repères
	var until := Time.get_ticks_msec() + int(time * 1000.0)
	m.point(func() -> Variant:
		if not is_instance_valid(it) or it.gone or Time.get_ticks_msec() > until:
			m.queue_free()
			return null
		return it.global_position + Vector3.UP * 0.25)


func _process(_delta: float) -> void:
	var shown: bool = Settings.get_value("hud") and not screen_view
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


func fade_to(alpha: float, duration: float) -> Tween:
	var t := create_tween()
	t.tween_property(fade, "color:a", alpha, duration)
	return t
