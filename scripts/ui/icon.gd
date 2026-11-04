class_name Icon
extends Control
## Icône dessinée en code, sans image : "glove", "bag", "pickaxe", "vacuum", "collector", "slot", "bill", "gear",
## "power" (quitter), "crate" (stockage), "left" / "right" (flèches, de la couleur color) ou "cube" (de la couleur color). Dessinée pour une boîte de 34 px, mise à l'échelle de la taille du contrôle.

var kind := "pickaxe"
var color := Color.WHITE
var _k := 1.0
var _o := Vector2.ZERO


func _init(k := "pickaxe", c := Color.WHITE) -> void:
	kind = k
	color = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(_o + Vector2(x, y) * _k, Vector2(w, h) * _k), c)


func _poly(points: Array, c: Color) -> void:
	var p := PackedVector2Array()
	for v in points:
		p.append(_o + v * _k)
	draw_colored_polygon(p, c)


func _line(points: Array, c: Color, width: float) -> void:
	var p := PackedVector2Array()
	for v in points:
		p.append(_o + v * _k)
	draw_polyline(p, c, width * _k)


func _draw() -> void:
	_k = minf(size.x, size.y) / 34.0
	_o = size / 2
	match kind:
		"glove":
			var skin := Color(0.85, 0.65, 0.4)
			_rect(-7, -2, 14, 13, skin)
			for f in 4:
				_rect(-7 + f * 3.6, -12, 2.6, 10, skin)
			_rect(-12, 0, 5, 3, skin)
			_rect(-7, 9, 14, 3, Color(0.55, 0.35, 0.2))
		"bag":
			var leather := Color(0.6, 0.4, 0.22)
			_rect(-10, -6, 20, 18, leather)
			_rect(-10, -6, 20, 6, leather.darkened(0.3))
			_line([Vector2(-5, -6), Vector2(-5, -12), Vector2(5, -12), Vector2(5, -6)], leather, 2)
		"pickaxe":
			_line([Vector2(-7, 13), Vector2(6, -9)], Color(0.8, 0.6, 0.35), 3)
			_line([Vector2(-7, -11), Vector2(4, -13), Vector2(14, -5)], Color(0.9, 0.95, 1), 3)
		"vacuum":
			# Comme en main : corps ardoise à bande orange, réservoir vitré plein de pépites, buse évasée.
			var slate := Color(0.24, 0.27, 0.31)
			var brass := Color(0.85, 0.66, 0.32)
			var metal := Color(0.72, 0.75, 0.78)
			_poly([Vector2(-11, 4), Vector2(-6, 4), Vector2(-8, 13), Vector2(-13, 13)], slate.darkened(0.3))
			_poly([Vector2(-16, -4), Vector2(2, -4), Vector2(4, 5), Vector2(-14, 5)], slate)
			_rect(-16, -1, 18, 3, Color(0.95, 0.55, 0.12))
			_rect(-13, -12, 13, 7, Color(0.6, 0.85, 0.95, 0.45))
			for nug in [[-11, -9, Color(0.76, 0.42, 0.22)], [-7.5, -10, Color(0.6, 0.6, 0.6)], [-4, -8.5, Color(0.66, 0.69, 0.72)]]:
				_rect(nug[0], nug[1], 3, 3, nug[2])
			_rect(-15, -13, 2, 9, brass)
			_rect(-1, -13, 2, 9, brass)
			_rect(2, -2.5, 9, 4, metal)
			_rect(5, -3.5, 2, 6, brass)
			_poly([Vector2(11, -2.5), Vector2(16, -7), Vector2(16, 6), Vector2(11, 1.5)], metal.lightened(0.15))
			draw_circle(_o + Vector2(-3, 2) * _k, 1.4 * _k, Color(0.3, 1, 0.5))
		"collector":
			var brick := Color(0.32, 0.29, 0.27)
			_rect(-3, -16, 6, 9, brick)
			_rect(-13, -8, 26, 22, brick)
			_rect(-8, 0, 16, 9, Color(0.02, 0.02, 0.025))
		"slot":
			_rect(-12, -13, 20, 27, Color(0.75, 0.12, 0.12))
			_rect(-9, -7, 14, 10, Color(0.96, 0.93, 0.85))
			for k in 3:
				draw_circle(_o + Vector2(-6.5 + k * 4.5, -2) * _k, 1.6 * _k, Color(0.85, 0.1, 0.15))
			_line([Vector2(8, 5), Vector2(14, -6)], Color(0.75, 0.78, 0.8), 2)
			draw_circle(_o + Vector2(14, -8) * _k, 2.6 * _k, Color(0.85, 0.1, 0.1))
		"bill":
			var green := Color(0.35, 0.65, 0.35)
			_rect(-15, -8, 30, 16, green)
			_rect(-12, -5, 24, 10, green.darkened(0.4))
			draw_circle(_o, 3.5 * _k, green)
		"gear":
			for t in 8:
				var a := t * TAU / 8
				var u := Vector2(cos(a), sin(a))
				var v := u.orthogonal()
				_poly([u * 7 - v * 2.5, u * 13 - v * 2.5, u * 13 + v * 2.5, u * 7 + v * 2.5], color)
			draw_circle(_o, 9.5 * _k, color)
			draw_circle(_o, 4 * _k, Color(0.02, 0.02, 0.025))
		"power":
			draw_arc(_o, 11 * _k, -PI / 2 + 0.7, 3 * PI / 2 - 0.7, 24, color, 3 * _k, true)
			_line([Vector2(0, -15), Vector2(0, -3)], color, 3)
		"cube":
			var q := 17.0
			_poly([Vector2(0, -q), Vector2(q, -q / 2), Vector2(0, 0), Vector2(-q, -q / 2)], color.lightened(0.25))
			_poly([Vector2(-q, -q / 2), Vector2(0, 0), Vector2(0, q), Vector2(-q, q / 2)], color)
			_poly([Vector2(0, 0), Vector2(q, -q / 2), Vector2(q, q / 2), Vector2(0, q)], color.darkened(0.3))
		"crate":
			# Caisse de stockage : planches, cornières sombres, croix de renfort.
			var wood := Color(0.62, 0.46, 0.26)
			_rect(-13, -11, 26, 24, wood)
			for y in [-4.0, 4.0]:
				_rect(-13, y - 0.5, 26, 1, wood.darkened(0.35))
			_line([Vector2(-11, -9), Vector2(11, 11)], wood.darkened(0.25), 2.5)
			for c in [Vector2(-13, -11), Vector2(10, -11), Vector2(-13, 10), Vector2(10, 10)]:
				_rect(c.x, c.y, 3, 3, Color(0.25, 0.25, 0.27))
		"left":
			_poly([Vector2(5, -9), Vector2(5, 9), Vector2(-6, 0)], color)
		"right":
			_poly([Vector2(-5, -9), Vector2(-5, 9), Vector2(6, 0)], color)
