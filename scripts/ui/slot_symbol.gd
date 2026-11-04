class_name SlotSymbol
extends Control
## Symbole de machine à sous dessiné en code et cerné de noir : "cherry", "bar", "bar2", "bar3", "bell", "heart",
## "diamond" ou "seven" ("" = case vide). Comme Icon : dessiné pour une boîte de 34 px, mis à l'échelle.
## Sert aux bandes des rouleaux et à la table des gains (rendues dans des SubViewport, voir SlotCabinet).

const INK := Color(0.06, 0.04, 0.04)

var kind := ""
var _k := 1.0
var _o := Vector2.ZERO


func _init(k := "") -> void:
	kind = k
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _p(v: Vector2) -> Vector2:
	return _o + v * _k


## Polygone plein, cerné.
func _poly(points: Array, c: Color) -> void:
	var p := PackedVector2Array()
	for v in points:
		p.append(_p(v))
	draw_colored_polygon(p, c)
	p.append(p[0])
	draw_polyline(p, INK, 2.0 * _k)


## Disque cerné (le cerne déborde : dessiner ensuite ce qui doit le recouvrir).
func _disc(c: Vector2, r: float, col: Color) -> void:
	draw_circle(_p(c), (r + 1.5) * _k, INK)
	draw_circle(_p(c), r * _k, col)


## Trait épais cerné.
func _stroke(points: Array, c: Color, width: float) -> void:
	var p := PackedVector2Array()
	for v in points:
		p.append(_p(v))
	draw_polyline(p, INK, (width + 3.0) * _k)
	draw_polyline(p, c, width * _k)


## Barre « BAR » de hauteur h centrée en y.
func _bar(y: float, h: float, c: Color) -> void:
	_poly([Vector2(-14, y - h / 2), Vector2(14, y - h / 2), Vector2(14, y + h / 2), Vector2(-14, y + h / 2)], c)
	draw_string(ThemeDB.fallback_font, _p(Vector2(-14, y + h * 0.3)), "BAR", HORIZONTAL_ALIGNMENT_CENTER,
		28 * _k, maxi(1, int(h * 0.85 * _k)), INK)


func _draw() -> void:
	_k = minf(size.x, size.y) / 34.0
	_o = size / 2
	match kind:
		"cherry":
			var green := Color(0.25, 0.6, 0.2)
			_stroke([Vector2(-6, 1), Vector2(-3, -6), Vector2(2, -13)], green, 2.0)
			_stroke([Vector2(7, 3), Vector2(6, -4), Vector2(2, -13)], green, 2.0)
			_poly([Vector2(2, -13), Vector2(8, -16), Vector2(14, -13), Vector2(8, -10)], green.lightened(0.15))
			for c in [Vector2(-6, 6), Vector2(7, 8)]:
				_disc(c, 6.0, Color(0.85, 0.1, 0.15))
				draw_circle(_p(c + Vector2(-2, -2)), 1.6 * _k, Color(1, 0.8, 0.8))
		"bar":
			_bar(0, 10, Color(0.95, 0.78, 0.25))
		"bar2":
			for y in [-6, 6]:
				_bar(y, 9, Color(0.35, 0.6, 0.95))
		"bar3":
			for y in [-10, 0, 10]:
				_bar(y, 7.5, Color(0.9, 0.25, 0.2))
		"seven":
			_poly([Vector2(-11, -14), Vector2(12, -14), Vector2(12, -9), Vector2(1, 15), Vector2(-6, 15), Vector2(5, -8),
				Vector2(-11, -8)], Color(0.9, 0.12, 0.1))
		"bell":
			var gold := Color(0.98, 0.78, 0.2)
			_disc(Vector2(0, -13), 2.5, gold)
			_disc(Vector2(0, 13), 3.0, gold.darkened(0.3))
			_poly([Vector2(-3, -12), Vector2(3, -12), Vector2(7, -8), Vector2(8, 1), Vector2(13, 8), Vector2(-13, 8),
				Vector2(-8, 1), Vector2(-7, -8)], gold)
			_poly([Vector2(-14, 8), Vector2(14, 8), Vector2(14, 11), Vector2(-14, 11)], gold.darkened(0.2))
			draw_colored_polygon(PackedVector2Array([_p(Vector2(-5, -8)), _p(Vector2(-3, -8)), _p(Vector2(-4, 3)),
				_p(Vector2(-6, 3))]), Color(1, 0.95, 0.7))
		"heart":
			var red := Color(0.9, 0.15, 0.3)
			var tip := [Vector2(-12.6, -0.5), Vector2(12.6, -0.5), Vector2(0, 13)]
			_poly(tip, INK)  # cerne du bas, recouvert ensuite
			for c in [Vector2(-6, -4), Vector2(6, -4)]:
				draw_circle(_p(c), 8.5 * _k, INK)
			for c in [Vector2(-6, -4), Vector2(6, -4)]:
				draw_circle(_p(c), 7.0 * _k, red)
			var fill := PackedVector2Array()
			for v in tip:
				fill.append(_p(v))
			draw_colored_polygon(fill, red)
			draw_circle(_p(Vector2(-7, -6)), 2.0 * _k, Color(1, 0.75, 0.8))
		"diamond":
			_poly([Vector2(-13, -4), Vector2(-7, -11), Vector2(7, -11), Vector2(13, -4)], Color(0.75, 0.95, 1))
			_poly([Vector2(-13, -4), Vector2(13, -4), Vector2(0, 15)], Color(0.35, 0.7, 0.95))
			for side in [-1, 1]:
				draw_polyline(PackedVector2Array([_p(Vector2(side * 7, -11)), _p(Vector2(side * 4, -4)), _p(Vector2(0, 15))]),
					INK, 1.0 * _k)
