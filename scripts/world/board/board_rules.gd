class_name BoardRules
extends RefCounted
## Page du grand écran (Board) avant une épreuve jamais réussie : ses règles seules, aussi grandes que l'écran le
## permet, et son nom en petit, en bas à droite, dans une bande que le texte ne recouvre jamais. Fond : le décor du
## sommeil en gris (DreamBackdrop, plain), très discret.

const MOST := 64  # taille du texte au plus (UiKit.size)
const LEAST := 20
const NAME := 26
const BAND := 52.0  # bande du bas, au nom de l'épreuve (px)
const ROOM := Vector2(0.88, 0.9)  # part de l'écran, hors bande, où tient le texte
const NAME_COLOR := Color(0.62, 0.64, 0.68)


static func build(b: Board) -> void:
	var root := b.screen.root
	root.add_child(DreamBackdrop.new(true))
	var room := Vector2(b.res.x, b.res.y - BAND) * ROOM
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_bottom = -BAND
	var text := UiKit.label(center, b.rules.text, MOST, Color.WHITE)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = room.x
	text.add_theme_constant_override("line_spacing", 0)
	text.add_theme_font_size_override("font_size", _fit(text.get_theme_font("font"), b.rules.text, room))
	var label := UiKit.label(root, b.rules.name, NAME, NAME_COLOR)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -BAND
	label.offset_right = -22.0


## Plus grande taille où le texte, retours à la ligne compris, tient dans room.
static func _fit(font: Font, text: String, room: Vector2) -> int:
	var px := UiKit.size(MOST)
	while px > UiKit.size(LEAST):
		var s := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, room.x, px)
		if s.x <= room.x and s.y <= room.y:
			break
		px -= 2
	return px
