class_name InfoArt
extends Control
## Images dessinées des cartes d'information (InfoPanel), sans asset et figées : "keys" (les quatre touches de
## déplacement, celles des paramètres, et la souris entourée de flèches), "group" (trois prisonniers et une bulle de
## chat), une icône d'Icon en grand (icon()) ou plusieurs côte à côte (icons()) ; "shake" : la même, entre deux flèches gauche et droite.

const KEY := Vector2(22, 20)  # touche
const GAP := 3.0
const CAP := Color(0.17, 0.18, 0.2)
const CAP_EDGE := Color(0.08, 0.085, 0.1)
const LIT := Color(0.95, 0.68, 0.3)  # UiKit.ACCENT
const INK := Color(0.9, 0.9, 0.88)
const MOVES := ["forward", "left", "back", "right"]

static var _boxes := {}  # styles des formes arrondies, par couleur et rayon

var kind := "keys"
var _labels := {}  # action -> nom de sa touche


func _init(k := "keys") -> void:
	kind = k
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for a in MOVES:
		_labels[a] = Settings.key_label(a)


## Une icône d'Icon en grand, centrée, sur un léger halo.
static func icon(k: String, c := Color.WHITE) -> Control:
	var art := InfoArt.new("glow")
	var i := Icon.new(k, c)
	art.add_child(i)
	i.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	i.custom_minimum_size = Vector2(44, 44)
	i.offset_left = -22
	i.offset_top = -22
	i.offset_right = 22
	i.offset_bottom = 22
	return art


## Dessin fait pour InfoPanel.DRAWN, qui ne suit pas la hauteur de l'image (le groupe, les épreuves) : le panneau le
## réduit en entier. Les touches, le halo et les icônes tiennent dans toute hauteur.
func fixed() -> bool:
	return not kind in ["keys", "glow", "shake"]


## Plusieurs icônes d'Icon côte à côte, chacune à sa couleur, sur le même halo.
static func icons(kinds: Array, colors: Dictionary) -> Control:
	var art := InfoArt.new("glow")
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in kinds:
		var i := Icon.new(k, colors[k])
		i.custom_minimum_size = Vector2(32, 32)
		i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(i)
	return art


func _draw() -> void:
	match kind:
		"keys":
			_keys()
		"group":
			_group()
		"glow", "shake":
			var c := size / 2
			for k in 4:
				draw_circle(c, 28.0 - k * 6.0, Color(1, 0.85, 0.6, 0.035 * (k + 1)))
			if kind == "shake":
				for s in [-1, 1]:  # flèches pleines, cernées de sombre
					var tip := c + Vector2(s * 56.0, 0)
					var shaft := Rect2(tip.x - (26.0 if s > 0 else -13.0), c.y - 4, 13, 8)
					draw_rect(shaft.grow(2), CAP_EDGE)
					draw_colored_polygon(PackedVector2Array([tip + Vector2(s * 2, 0), tip - Vector2(s * 16, 13), tip - Vector2(s * 16, -13)]), CAP_EDGE)
					draw_rect(shaft, LIT)
					draw_colored_polygon(PackedVector2Array([tip, tip - Vector2(s * 14, 11), tip - Vector2(s * 14, -11)]), LIT)


func _keys() -> void:
	var center := Vector2(size.x * 0.38, size.y / 2)
	var places := {
		"forward": center + Vector2(-KEY.x / 2, -KEY.y - GAP / 2),
		"left": center + Vector2(-KEY.x * 1.5 - GAP, GAP / 2),
		"back": center + Vector2(-KEY.x / 2, GAP / 2),
		"right": center + Vector2(KEY.x / 2 + GAP, GAP / 2),
	}
	for a in MOVES:
		_cap(places[a], _labels[a])
	_mouse(Vector2(size.x * 0.75, size.y / 2))


## Touche à l'ancienne : dessus clair sur un socle sombre.
func _cap(at: Vector2, text: String) -> void:
	_round(Rect2(at + Vector2(0, 3), KEY), CAP_EDGE, 3)
	var top := Rect2(at, KEY)
	_round(top, CAP, 3)
	if text.begins_with("{mouse:"):  # bouton de souris : son icône sur la touche
		IconMouse.paint(self, top.get_center(), (KEY.y - 3) / 34.0, int(text.trim_prefix("{mouse:").trim_suffix("}")))
		return
	var font := UiKit.TEXT_FONT
	var px := UiKit.size(11)
	while px > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > KEY.x - 4:
		px -= 1
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var base := top.position + Vector2((KEY.x - w) / 2, KEY.y / 2 + px * 0.32)
	draw_string(font, base.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)


## Souris : corps arrondi, molette orange, flèches tout autour (on regarde dans toutes les directions).
func _mouse(at: Vector2) -> void:
	var body := Rect2(at - Vector2(12, 18), Vector2(24, 36))
	_round(Rect2(body.position + Vector2(0, 2), body.size), CAP_EDGE, 12)
	_round(body, CAP, 12)
	draw_line(body.position + Vector2(12, 1), body.position + Vector2(12, 14), CAP_EDGE, 1.0)
	_round(Rect2(body.position + Vector2(10.5, 5), Vector2(3, 6)), LIT, 1)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var tip: Vector2 = at + d * 27.0
		var n: Vector2 = d.orthogonal() * 3.0
		draw_colored_polygon(PackedVector2Array([tip, tip - d * 4.0 + n, tip - d * 4.0 - n]), Color(INK, 0.7))


## Trois prisonniers, celui du milieu en combinaison orange, et une bulle de chat.
func _group() -> void:
	var base := Vector2(size.x / 2, size.y - 10)
	for i in [-1, 1, 0]:
		var at := base + Vector2(i * 38.0, -4.0 if i == 0 else 0.0)
		var c := LIT if i == 0 else Color(0.55, 0.56, 0.58)
		_round(Rect2(at + Vector2(-13, -34), Vector2(26, 34)), c.darkened(0.35), 9)
		draw_circle(at + Vector2(0, -44), 9.0, c.darkened(0.2))
	var bubble := Rect2(base + Vector2(16, -78), Vector2(40, 20))
	_round(bubble, INK, 6)
	var tail := bubble.position + Vector2(8, bubble.size.y)
	draw_colored_polygon(PackedVector2Array([tail, tail + Vector2(8, 0), tail + Vector2(-2, 6)]), INK)
	for k in 3:
		draw_circle(bubble.get_center() + Vector2((k - 1) * 9.0, 0), 2.2, CAP)


func _round(r: Rect2, c: Color, radius: int) -> void:
	var key := c.to_html() + str(radius)
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(radius)
		_boxes[key] = s
	draw_style_box(_boxes[key], r)
