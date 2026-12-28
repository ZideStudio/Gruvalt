class_name MarketChart
## Dessins des écrans de la Bourse (MarketScreens), en pixels carrés : flèche de tendance d'un minerai (simple, ou
## double, deux triangles l'un dans l'autre, pour un changement brusque : `market.sharp`).

const BG := Color(0.015, 0.018, 0.022)  # fond des écrans
const UP := Color(0.45, 0.85, 0.4)
const DOWN := Color(0.9, 0.35, 0.3)
const GOLD := Color(0.95, 0.72, 0.2)  # pénurie (Shortage), aussi dans les lunettes RA
const P := 3.0  # pixel des flèches (px de l'écran)
const N := 5  # rangées d'un triangle
const STACK := 3  # décalage du second triangle (pixels)
const H := 48.0  # hauteur du cadre d'une flèche


## Flèche pour une variation d (part) : rien si le cours n'a presque pas bougé (`market.steady`) ; p, h : pixel et
## hauteur du cadre (plus petits dans le HUD, ArMarket).
static func arrow(d: float, p := P, h := H) -> Control:
	var c := _canvas(Vector2((2 * N - 1) * p, h))
	if absf(d) < float(Market.cfg().steady):
		return c
	var up := d > 0.0
	var col := UP if up else DOWN
	var double := absf(d) >= float(Market.cfg().sharp)
	c.draw.connect(func() -> void:
		var cx := c.size.x / 2.0
		var top := roundf((c.size.y - (N + (STACK if double else 0)) * p) / 2.0)
		if not double:
			_tri(c, cx, top, up, col, p)
			return
		var back := top if up else top + STACK * p  # pointe la plus avancée
		var front := top + STACK * p if up else top
		_tri(c, cx, back, up, col, p)
		_tri(c, cx, front - p if up else front + p, up, BG, p)  # liseré sombre qui détache le triangle de devant
		_tri(c, cx, front, up, col, p))
	return c


## Fond doré de la ligne d'un minerai en pénurie.
static func gold() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(GOLD, 0.16)
	s.border_color = GOLD
	s.set_border_width_all(2)
	return s


## Triangle de N rangées, pointe en haut (up) ou en bas.
static func _tri(c: Control, cx: float, top: float, up: bool, col: Color, p := P) -> void:
	for i in N:
		var wide := (2 * i + 1) * p
		c.draw_rect(Rect2(roundf(cx - wide / 2.0), top + (i if up else N - 1 - i) * p, wide, p), col)


static func _canvas(size: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = size
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
