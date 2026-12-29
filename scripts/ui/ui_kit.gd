class_name UiKit
extends RefCounted
## Petites briques d'interface partagées par les écrans 3D : textes, boutons, icônes, pastilles, styles. Polices :
## Jersey 15 pour tous les textes (police par défaut du projet), Science Gothic grasse (700) pour les titres (title()),
## Rubik Pixels, celle du logo, pour le nom du jeu et l'argent du grand écran seulement (logo()).

const TEXT_FONT := preload("res://fonts/Jersey15-Regular.ttf")
const BIG := ["", "NUM_K", "NUM_M", "NUM_B", "NUM_T"]  # suffixes des grands montants (money), clés de langue
const TITLE_FONT := preload("res://fonts/ScienceGothic-Bold.ttf")
const LOGO_FONT := preload("res://fonts/RubikPixels-Regular.ttf")
## Jersey 15 est plus petite que l'ancienne police à taille égale : les tailles de texte passent par size().
const FONT_SCALE := 1.36
const TEXT := Color(0.92, 0.92, 0.9)
const DIM := Color(0.55, 0.56, 0.58)
const ACCENT := Color(0.95, 0.68, 0.3)
const PANEL := Color(0.09, 0.09, 0.1)

static var _bold: FontVariation


## Taille de police réelle d'un texte en Jersey 15, pour une taille pensée avec l'ancienne police.
static func size(px: int) -> int:
	return roundi(px * FONT_SCALE)


static func label(parent: Control, text: String, font_size := 13, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size(font_size))
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


## Titre en Science Gothic (taille telle quelle).
static func title(parent: Control, text: String, font_size: int, color := ACCENT) -> Label:
	var l := label(parent, text, font_size, color)
	l.add_theme_font_override("font", TITLE_FONT)
	l.add_theme_font_size_override("font_size", font_size)
	return l


## « GRUVALT » ou argent du grand écran, en Rubik Pixels (taille telle quelle).
static func logo(parent: Control, text: String, font_size: int, color := ACCENT) -> Label:
	var l := title(parent, text, font_size, color)
	l.add_theme_font_override("font", LOGO_FONT)
	backed(l, font_size, color.darkened(0.45), color.darkened(0.85))
	return l


## Rubik Pixels est faite de points espacés, transparents entre eux : un contour de couleur fill, à peine plus large
## que ces trous, les comble ; edge (si opaque) cerne le tout d'un fin liseré, par l'ombre sans décalage.
static func backed(l: Label, font_size: int, fill: Color, edge := Color(0, 0, 0, 0)) -> void:
	var k := maxi(1, ceili(font_size * 0.015))
	l.add_theme_color_override("font_outline_color", fill)
	l.add_theme_constant_override("outline_size", k)
	if edge.a <= 0.0:
		return
	l.add_theme_color_override("font_shadow_color", edge)
	l.add_theme_constant_override("shadow_outline_size", k + maxi(2, roundi(font_size * 0.02)))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)


static func button(parent: Control, text: String, fn: Callable, min_size := Vector2.ZERO) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	if fn.is_valid():
		b.pressed.connect(fn)
	parent.add_child(b)
	return b


static func icon(parent: Control, kind: String, px: int, c := Color.WHITE) -> Icon:
	var i := Icon.new(kind, c)
	i.custom_minimum_size = Vector2(px, px)
	parent.add_child(i)
	return i


## Icône posée à cheval sur le coin haut droit de c, débordant de lui (couronne de l'hôte, étoile d'un favori).
static func corner(c: Control, kind: String, px: int, tint := Color.WHITE) -> Icon:
	var i := Icon.new(kind, tint)
	c.add_child(i)
	i.size = Vector2(px, px)
	i.position = Vector2(c.custom_minimum_size.x - px / 2.0, -px / 2.0)
	return i


static func flat(bg: Color, radius := 4, border := Color(0, 0, 0, 0), bottom := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(4)
	s.border_color = border
	s.border_width_bottom = bottom
	return s


## Pastille arrondie (fond sombre) contenant une rangée horizontale.
static func pill(parent: Control) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(PANEL, 6))
	parent.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	p.add_child(row)
	return row


## Montant : exact sous 10 000, chiffres groupés par trois (9 999) ; au-delà, trois chiffres significatifs et un
## suffixe (12,3K · 123K · 1,23M · 12,3B ; zéros finaux ôtés : 63K, 1,2M), virgule ou point selon la langue
## (DECIMAL_SEP). Toujours tronqué, jamais
## arrondi vers le haut : on n'affiche pas plus que ce qu'on a (les prix entiers le sont aussi, Economy.upgrade_cost).
static func money(v: float) -> String:
	var a := absf(v)
	var sign := "-" if v < 0.0 else ""
	if a < 10000.0:
		var digits := str(int(a))
		var out := ""
		while digits.length() > 3:
			out = " " + digits.right(3) + out
			digits = digits.left(-3)
		return sign + digits + out
	var k := 0
	while a >= 1000.0 and k < BIG.size() - 1:
		a /= 1000.0
		k += 1
	var decimals := 2 if a < 10.0 else 1 if a < 100.0 else 0
	var scale := pow(10.0, decimals)
	var text := ("%." + str(decimals) + "f") % (floorf(a * scale + 1e-6) / scale)
	if decimals > 0:
		text = text.rstrip("0").trim_suffix(".")
	return sign + text.replace(".", String(TranslationServer.translate("DECIMAL_SEP"))) + String(TranslationServer.translate(BIG[k]))


static func spacer(parent: Control) -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(s)
	return s


static func rule(parent: Control) -> void:
	var r := ColorRect.new()
	r.color = Color(1, 1, 1, 0.08)
	r.custom_minimum_size.y = 1
	parent.add_child(r)


## Texte et icônes en une rangée : « {bill} » devient le billet, « {ore:m} » une pépite du matériau m (cube à sa
## couleur), « {medal:n} » la médaille de la place n, « {bonus:id} » un bonus de la salle, de px pixels. Rien n'y capte la souris : le bouton qui la porte reste cliquable.
static func rich(parent: Control, text: String, px: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var rest := _unbracket(text)
	while true:
		var i := rest.find("{")
		var j := rest.find("}", maxi(i, 0))
		if i < 0 or j < 0:
			break
		_rich_text(row, rest.left(i))
		var token := rest.substr(i + 1, j - i - 1)
		if token == "bill":
			_rich_icon(row, "bill", px)
		elif token.begins_with("ore:"):
			_rich_icon(row, "cube", px, Economy.color(token.substr(4)))
		elif token.begins_with("mouse:"):
			_rich_icon(row, "mouse_" + token.substr(6), px)
		elif token.begins_with("medal:"):
			_rich_icon(row, "medal_" + token.substr(6), px)
		elif token.begins_with("bonus:"):
			_rich_icon(row, "bonus_" + token.substr(6), px)
		rest = rest.substr(j + 1)
	_rich_text(row, rest)
	return row


## Texte qui passe à la ligne, icônes comprises : un paragraphe par ligne, chacun en mots (et icônes) qui s'écoulent.
## « *texte* » : l'essentiel, en gras à la couleur du jeu (ACCENT), sur un ou plusieurs mots.
static func flow(parent: Control, text: String, px: int, color: Color) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(col)
	var strong := false
	for line in _unbracket(text).split("\n"):
		if line.strip_edges().is_empty():
			var gap := Control.new()
			gap.custom_minimum_size.y = size(px) * 0.4
			col.add_child(gap)
			continue
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", roundi(size(px) * 0.28))
		row.add_theme_constant_override("v_separation", -2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(row)
		for word in line.split(" ", false):
			strong = _word(row, word, px, color, strong)


## Un mot : texte et icônes collés ({bill}, {ore:m}, {mouse:n}), sans espace entre eux ; chaque « * » ouvre ou ferme
## l'essentiel (strong). Rend où il en est à la fin du mot.
static func _word(row: HFlowContainer, word: String, px: int, color: Color, strong := false) -> bool:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var parts := word.split("*")
	for k in parts.size():
		if k > 0:
			strong = not strong
		_pieces(box, parts[k], px, ACCENT if strong else color, strong)
	return strong


## Texte gras : Jersey 15 épaissie, à peine (elle n'a qu'une graisse, et ses creux se bouchent vite) : la couleur fait le reste.
static func bold() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = TEXT_FONT
		_bold.variation_embolden = 0.3
	return _bold


static func _pieces(box: HBoxContainer, text: String, px: int, color: Color, strong: bool) -> void:
	var rest := text
	while not rest.is_empty():
		var i := rest.find("{")
		var j := rest.find("}", maxi(i, 0))
		if i < 0 or j < 0:
			_text(box, rest, px, color, strong)
			return
		if i > 0:
			_text(box, rest.left(i), px, color, strong)
		var token := rest.substr(i + 1, j - i - 1)
		var px_icon := roundi(size(px) * 0.85)
		var mark: Icon = null
		if token == "bill":
			mark = icon(box, "bill", px_icon)
		elif token.begins_with("ore:"):
			mark = icon(box, "cube", roundi(px_icon * 0.75), Economy.color(token.substr(4)))
		elif token.begins_with("mouse:"):
			mark = icon(box, "mouse_" + token.substr(6), roundi(px_icon * 1.15))
		if mark:
			mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rest = rest.substr(j + 1)


static func _text(box: HBoxContainer, text: String, px: int, color: Color, strong: bool) -> void:
	var l := label(box, text, px, color)
	if strong:
		l.add_theme_font_override("font", bold())


## « [{mouse:n}] » → « {mouse:n} » : l'icône de souris tient lieu de touche, sans crochets.
static func _unbracket(text: String) -> String:
	return RegEx.create_from_string("\\[(\\{mouse:\\d+\\})\\]").sub(text, "$1", true)


static func _rich_text(row: HBoxContainer, text: String) -> void:
	if not text.is_empty():
		var l := Label.new()
		l.text = text
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)


static func _rich_icon(row: HBoxContainer, kind: String, px: int, c := Color.WHITE) -> void:
	var i := icon(row, kind, px, c)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
