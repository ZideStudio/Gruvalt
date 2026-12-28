class_name MenuSticky
extends Control
## Titre de section collé en haut d'une liste défilante des paramètres (MenuSettings.section) : celui de la section
## dont le titre est passé au-dessus du bord, tant qu'une de ses lignes reste visible ; le titre suivant le pousse
## vers le haut en arrivant. Bandeau sombre qui masque les lignes dessous, posé sur la liste dans un cadre commun
## (MenuSettings.build), recalé à chaque image.

const BG := Color(0.05, 0.055, 0.065, 0.94)
const PAD := 3.0  # sous le titre, avant le filet

var scroll: ScrollContainer
var rows: Control
var heads: Array[Label] = []
var _title: Label
var _push := 0.0


static func attach(frame: Control, scroll_box: ScrollContainer, list: Control, titles: Array[Label]) -> void:
	if titles.is_empty():
		return
	var s := MenuSticky.new()
	s.scroll = scroll_box
	s.rows = list
	s.heads = titles
	s.clip_contents = true
	s.visible = false
	s.mouse_filter = Control.MOUSE_FILTER_PASS  # cache les lignes dessous, laisse passer la molette
	frame.add_child(s)
	s._title = UiKit.title(s, "", titles[0].get_theme_font_size("font_size"), UiKit.ACCENT)


func _process(_dt: float) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(rows):
		return
	var top := scroll.global_position.y
	var cur := -1
	for i in heads.size():
		if heads[i].global_position.y < top - 0.5:
			cur = i
	visible = cur >= 0
	if cur < 0:
		return
	var h := heads[cur].size.y + PAD + 1.0
	_push = 0.0
	if cur + 1 < heads.size():  # le titre suivant arrive : il pousse celui-ci
		_push = minf(0.0, heads[cur + 1].global_position.y - top - h - 6.0)
	position = Vector2.ZERO
	size = Vector2(rows.size.x, maxf(0.0, h + _push))
	_title.text = heads[cur].text
	_title.position = Vector2(0, _push)
	queue_redraw()


func _draw() -> void:
	var h := _title.size.y + PAD + 1.0
	draw_rect(Rect2(0, _push, size.x, h), BG)
	draw_rect(Rect2(0, _push + h - 1.0, size.x, 1.0), Color(1, 1, 1, 0.08))
