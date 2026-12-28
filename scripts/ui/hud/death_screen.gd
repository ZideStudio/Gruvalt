class_name DeathScreen
extends CanvasLayer
## « VOUS ÊTES MORT » (DeathFall) : sur le noir des yeux fermés, le texte rouge apparaît, tient, puis s'efface.
## Au-dessus de tout, paupières comprises.

signal finished

const HOLD := 2.6  # texte tenu (s)
const FADE := 0.8


func _ready() -> void:
	layer = 11  # au-dessus des paupières (Eyelids)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var label := Label.new()
	label.text = tr("YOU_DIED")
	label.add_theme_font_override("font", UiKit.TITLE_FONT)
	label.add_theme_font_size_override("font_size", UiKit.size(64))
	label.add_theme_color_override("font_color", Color(0.78, 0.06, 0.04))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(label, "modulate:a", 1.0, FADE)
	t.tween_interval(HOLD)
	t.tween_property(label, "modulate:a", 0.0, FADE)
	t.tween_callback(func():
		finished.emit()
		queue_free())
