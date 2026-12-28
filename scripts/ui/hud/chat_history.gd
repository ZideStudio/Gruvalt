class_name ChatHistory
extends ScrollContainer
## Historique du chat de la session (depuis l'entrée dans le groupe), montré quand la saisie est ouverte : les mêmes
## lignes que le fil, toutes, collées en bas au-dessus de la saisie. Défilement glissé au pixel près (molette n'importe
## où, Page haut / bas : Chat ; ou la barre tirée) ; collé en bas tant qu'on n'est pas remonté. Chaque ligne est
## ajoutée une fois, jamais refaite ; au-delà de KEEP, les plus vieilles partent. Vidé en quittant le groupe.

const KEEP := 200  # lignes gardées
const HEIGHT := 140.0  # px de la zone
const STEP := 36.0  # px par cran de molette
const EASE := 16.0  # vitesse du glissé (part de l'écart rattrapée par seconde, en exponentielle)
const FADE := 0.12
const SEP := 2
const WIDTH := 240.0  # largeur du chat (fil, historique)
const FONT := 10
const BG := Color(0, 0, 0, 0.3)

var _list := VBoxContainer.new()
var _bar: VScrollBar
var _target := 0.0
var _set := 0.0  # dernière valeur posée ici : une autre vient de la barre tirée à la main
var _stick := true
var _snap := 0  # images où la vue saute droit en bas (mise en page de l'ouverture)


func _ready() -> void:
	visible = false
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # la molette est lue par Chat, partout à l'écran
	focus_mode = Control.FOCUS_NONE
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	custom_minimum_size.y = HEIGHT
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_theme_constant_override("scrollbar_v_separation", 2)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.alignment = BoxContainer.ALIGNMENT_END
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", SEP)
	add_child(_list)
	_bar = get_v_scroll_bar()
	_bar.focus_mode = Control.FOCUS_NONE
	_bar.add_theme_stylebox_override("scroll", _flat(Color(0, 0, 0, 0.3)))
	_bar.add_theme_stylebox_override("scroll_focus", _flat(Color(0, 0, 0, 0.3)))
	_bar.add_theme_stylebox_override("grabber", _flat(Color(1, 1, 1, 0.45)))
	_bar.add_theme_stylebox_override("grabber_highlight", _flat(Color(1, 1, 1, 0.7)))
	_bar.add_theme_stylebox_override("grabber_pressed", _flat(Color(1, 1, 1, 0.85)))


func add(text: String, color: Color) -> void:
	line(_list, text, color)
	if _list.get_child_count() <= KEEP:
		return
	var old := _list.get_child(0) as Control
	var h := old.size.y + SEP
	old.free()
	if visible and not _stick:  # la vue reste sur les mêmes lignes
		_target -= h
		_bar.value -= h
		_set = _bar.value


func clear() -> void:
	for c in _list.get_children():
		c.free()
	_stick = true


func open() -> void:
	visible = true
	set_process(true)
	_stick = true
	_snap = 3
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, FADE)


func close() -> void:
	visible = false
	set_process(false)


## Défile de px (négatif : vers les anciens messages).
func scroll_by(px: float) -> void:
	_target = clampf(_target + px, 0.0, _top())
	_stick = _target >= _top() - 1.0


func page(dir: int) -> void:
	scroll_by(dir * maxf(_bar.page - STEP, STEP))


func _process(dt: float) -> void:
	var top := _top()
	if absf(_bar.value - _set) > 0.5:  # barre tirée à la main
		_target = _bar.value
		_stick = _target >= top - 1.0
	if _stick:
		_target = top
	_target = clampf(_target, 0.0, top)
	var d := _target - _bar.value
	var v := _target
	if _snap > 0:
		_snap -= 1
	elif absf(d) > 1.0:
		v = _bar.value + signf(d) * minf(absf(d), maxf(absf(d) * (1.0 - exp(-EASE * dt)), 1.0))
	_bar.value = roundf(v)  # au pixel : le texte ne bave pas entre deux pixels
	_set = _bar.value


func _top() -> float:
	return maxf(_bar.max_value - _bar.page, 0.0)


## Une ligne du chat (fil et historique) : texte sur un fond à sa mesure, ajoutée à parent.
static func line(parent: Control, text: String, color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", box(BG))
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UiKit.size(FONT))
	l.add_theme_color_override("font_color", color)
	panel.add_child(l)
	parent.add_child(panel)
	var w := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.size(FONT)).x
	l.custom_minimum_size.x = minf(ceilf(w) + 2.0, WIDTH - 8.0)  # ligne courte : fond à sa mesure
	return panel


static func box(c: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.content_margin_left = 4
	b.content_margin_right = 4
	b.content_margin_top = 1
	b.content_margin_bottom = 1
	return b


static func _flat(c: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.content_margin_left = 1
	b.content_margin_right = 1
	return b
