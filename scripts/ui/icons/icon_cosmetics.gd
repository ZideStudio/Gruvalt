class_name IconCosmetics
extends RefCounted
## Icônes des cosmétiques (Icon) : palette de peintre (case de l'accueil du terminal), salle et ascenseur (onglets).
## Tracées proprement : contours courbes réguliers, coins arrondis, bords lissés (anticrénelage), traits cernés.

const WOOD := Color(0.8, 0.62, 0.42)
const INK := Color(0.1, 0.09, 0.1, 0.85)  # trait qui cerne
const STEEL := Color(0.58, 0.6, 0.64)
const GLASS := Color(0.62, 0.82, 0.92)
const ORANGE := Color(0.95, 0.55, 0.12)


static func draw(ic: Icon, kind: String) -> void:
	match kind:
		"cosmetics":
			_palette(ic)
		"room":
			_room(ic)
		"elevator":
			_elevator(ic)


## Palette : ovale régulier creusé d'une encoche arrondie, trou du pouce, quatre godets, pinceau posé en travers.
static func _palette(ic: Icon) -> void:
	var pts := PackedVector2Array()
	for i in 72:
		var a := TAU * i / 72.0
		var dip := 0.3 * exp(-pow(wrapf(a - 0.8, -PI, PI) / 0.3, 2))  # encoche, en bas à droite
		pts.append(_at(ic, (Vector2(cos(a) * 15.0, sin(a) * 11.5) * (1.0 - dip)).rotated(-0.12) + Vector2(-0.5, 1)))
	ic.draw_colored_polygon(pts, WOOD)
	_outline(ic, pts, WOOD.darkened(0.5))
	_dot(ic, Vector2(-6, 5), 2.6, Color(0.14, 0.12, 0.12))  # trou du pouce
	var dabs := [[Vector2(-9.5, -2), Color(0.9, 0.22, 0.22)], [Vector2(-4.5, -7), Color(1.0, 0.8, 0.22)],
		[Vector2(2, -8), Color(0.3, 0.78, 0.38)], [Vector2(8.5, -5), Color(0.3, 0.55, 1.0)]]
	for d in dabs:
		_dot(ic, d[0], 2.7, d[1])
		ic.draw_circle(_at(ic, d[0] + Vector2(-0.8, -0.9)), 0.8 * ic._k, Color(1, 1, 1, 0.55), true, -1.0, true)
	# Pinceau : manche, virole, touffe trempée de rose, dans le même axe.
	var top := Vector2(15.5, -14.5)
	var dir := (Vector2(4, 6) - top).normalized()
	_stroke(ic, top, top + dir * 14.0, 2.6, Color(0.55, 0.35, 0.2))
	_stroke(ic, top + dir * 14.0, top + dir * 17.0, 3.0, Color(0.78, 0.8, 0.84))
	var n := dir.orthogonal()
	var base := top + dir * 17.5
	var tip := PackedVector2Array([_at(ic, base + n * 1.6), _at(ic, base + dir * 3.0 + n * 1.0), _at(ic, base + dir * 5.0),
		_at(ic, base + dir * 3.0 - n * 1.0), _at(ic, base - n * 1.6)])
	ic.draw_colored_polygon(tip, Color(0.9, 0.35, 0.62))
	_outline(ic, tip, Color(0.9, 0.35, 0.62).darkened(0.5))


## Salle vue de face, tout d'équerre : mur du fond, bandeau du plafond, deux fenêtres, sol, porte palière orange.
static func _room(ic: Icon) -> void:
	_box(ic, Rect2(-14, -13, 28, 26), 3.0, Color(0.72, 0.73, 0.76))
	_box(ic, Rect2(-12, 5, 24, 6), 1.5, Color(0.5, 0.51, 0.55), false)
	_box(ic, Rect2(-8, -11, 16, 1.6), 0.8, Color(0.92, 0.97, 1), false)
	for x in [-11.0, 5.0]:
		_box(ic, Rect2(x, -7, 6, 4), 1.0, GLASS)
	_box(ic, Rect2(-3.5, -4, 7, 9), 1.2, ORANGE)
	ic.draw_circle(_at(ic, Vector2(2, 1)), 0.7 * ic._k, ORANGE.darkened(0.55), true, -1.0, true)


## Ascenseur vu de face : encadrement d'acier, cabine claire, portes vitrées entrouvertes, flèche de montée.
static func _elevator(ic: Icon) -> void:
	_box(ic, Rect2(-12, -14, 24, 28), 3.0, STEEL)
	_box(ic, Rect2(-9.5, -8, 19, 20), 1.5, Color(0.9, 0.9, 0.88))
	for x in [-9.5, 2.0]:
		_box(ic, Rect2(x, -8, 7.5, 20), 1.0, GLASS)
	var arrow := PackedVector2Array([_at(ic, Vector2(0, -12.5)), _at(ic, Vector2(3.5, -9.5)), _at(ic, Vector2(-3.5, -9.5))])
	ic.draw_colored_polygon(arrow, ORANGE)
	_outline(ic, arrow, ORANGE.darkened(0.5))


## Point du dessin (boîte de 34 px, centrée) dans le repère de l'icône.
static func _at(ic: Icon, p: Vector2) -> Vector2:
	return ic._o + p * ic._k


## Rectangle aux coins arrondis de rayon r, cerné (line) ou non.
static func _box(ic: Icon, r: Rect2, radius: float, c: Color, line := true) -> void:
	var pts := PackedVector2Array()
	var corners := [[r.end, 0.0], [Vector2(r.position.x, r.end.y), PI / 2], [r.position, PI], [Vector2(r.end.x, r.position.y), PI * 1.5]]
	for k in corners:
		var center: Vector2 = k[0] + Vector2(-radius if k[0].x > r.get_center().x else radius, -radius if k[0].y > r.get_center().y else radius)
		for i in 7:
			pts.append(_at(ic, center + Vector2.from_angle(k[1] + PI / 2 * i / 6.0) * radius))
	ic.draw_colored_polygon(pts, c)
	if line:
		_outline(ic, pts, c.darkened(0.5))


## Contour fermé, lissé.
static func _outline(ic: Icon, pts: PackedVector2Array, c: Color) -> void:
	var loop := pts.duplicate()
	loop.append(pts[0])
	ic.draw_polyline(loop, c, maxf(1.0, 0.9 * ic._k), true)


## Disque cerné.
static func _dot(ic: Icon, at: Vector2, radius: float, c: Color) -> void:
	ic.draw_circle(_at(ic, at), radius * ic._k, c, true, -1.0, true)
	ic.draw_circle(_at(ic, at), radius * ic._k, c.darkened(0.5), false, maxf(1.0, 0.7 * ic._k), true)


## Trait épais aux bouts ronds.
static func _stroke(ic: Icon, a: Vector2, b: Vector2, width: float, c: Color) -> void:
	ic.draw_line(_at(ic, a), _at(ic, b), c, width * ic._k, true)
	for p in [a, b]:
		ic.draw_circle(_at(ic, p), width * ic._k / 2, c, true, -1.0, true)
