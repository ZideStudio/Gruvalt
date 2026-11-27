class_name Scramble
extends Control
## Texte pas encore découvert : des pixels brouillés à sa place, de sa largeur, illisibles. Le motif vient d'un
## hachage du texte : il ne bouge pas d'une image à l'autre, et ne trahit que la longueur du texte.

const CELL := 2.0  # côté d'un pixel brouillé

var text := ""
var color := Color(1, 1, 1, 0.55)
var font_size := 10


## font_size : taille pensée comme pour UiKit.label (passée par UiKit.size).
static func make(parent: Control, t: String, fs := 10, c := Color(1, 1, 1, 0.55)) -> Scramble:
	var s := Scramble.new()
	s.text = t
	s.font_size = fs
	s.color = c
	var px := UiKit.size(fs)
	s.custom_minimum_size = Vector2(UiKit.TEXT_FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x,
		UiKit.TEXT_FONT.get_height(px))
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)
	return s


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(text)
	var rows := maxi(2, int(size.y * 0.45 / CELL))
	var top := (size.y - rows * CELL) / 2.0
	var cols := int(size.x / CELL)
	var n := maxi(1, text.length())
	for x in cols:
		var ch := text[mini(n - 1, x * n / maxi(1, cols))] if not text.is_empty() else "x"
		var blank := ch == " "
		for y in rows:
			var on := rng.randf() < 0.55
			if on and not blank:
				draw_rect(Rect2(Vector2(x * CELL, top + y * CELL), Vector2.ONE * CELL), Color(color, color.a * rng.randf_range(0.4, 1.0)))
