class_name InfoTab
extends PanelContainer
## Carte d'information réduite devant un écran (Hud.screen_view) : une flèche, couleur du repère d'objectif, qui
## scintille comme lui, et le titre seul ; la ligne verte du bas reste (InfoPanel.draw_line).

const WIDTH := 150.0

var _row := HBoxContainer.new()
var _arrow := Control.new()
var _t := 0.0


func _init(style: StyleBox, line: Callable) -> void:
	add_theme_stylebox_override("panel", style)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	size_flags_horizontal = Control.SIZE_SHRINK_END
	draw.connect(line.bind(self))
	_row.add_theme_constant_override("separation", 6)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_arrow.custom_minimum_size = Vector2(10, 12)
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_arrow.draw.connect(_draw_arrow)
	_row.add_child(_arrow)


func set_title(title: String, px: int) -> void:
	for child in _row.get_children():
		if child != _arrow:
			_row.remove_child(child)
			child.queue_free()
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.add_child(col)
	UiKit.flow(col, title, px, Color.WHITE)


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_arrow.queue_redraw()


func _draw_arrow() -> void:
	var s := _arrow.size
	var c := Color(InfoMarker.COLOR, 0.85 + 0.15 * (0.5 + 0.5 * sin(_t * 4.5)))
	_arrow.draw_colored_polygon(PackedVector2Array([Vector2(0, s.y / 2), Vector2(s.x, 0), Vector2(s.x, s.y)]), c)
