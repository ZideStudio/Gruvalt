class_name IconCosmetics
extends RefCounted
## Icônes des cosmétiques (Icon) : palette de peintre (case de l'accueil du terminal), salle et ascenseur (onglets),
## dés (skin aléatoire).
## Tracés lissés (anticrénelage) : palette en disques et traits ; salle et ascenseur : coins arrondis, traits cernés.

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
		"random":
			_dice(ic)


## Palette, simple et lisse (disques et traits anticrénelés, aplats sans reflet ni ombre) : deux disques fondus en un
## haricot bien rond, trou du pouce, quatre godets, pinceau droit en travers.
static func _palette(ic: Icon) -> void:
	for d in [[Vector2(-3, 1), 12.5], [Vector2(6.5, -3.5), 9.5]]:
		_disc(ic, d[0], d[1], WOOD)
	_disc(ic, Vector2(-8, 6), 2.8, Color(0.16, 0.11, 0.08))  # trou du pouce
	for d in [[Vector2(-9, -2.5), Color(0.9, 0.22, 0.22)], [Vector2(-2.5, -6.5), Color(1.0, 0.78, 0.2)],
			[Vector2(5, -7), Color(0.3, 0.76, 0.36)], [Vector2(10.5, -2), Color(0.28, 0.55, 1.0)]]:
		_disc(ic, d[0], 3.0, d[1])
	var a := Vector2(15, 15)  # pinceau, du bout du manche vers la pointe : manche, virole, touffe effilée
	var dir := Vector2(-1, -1).normalized()
	_bar(ic, a, a + dir * 10.5, 2.8, Color(0.5, 0.3, 0.16))
	_bar(ic, a + dir * 10.5, a + dir * 13.5, 3.4, Color(0.8, 0.82, 0.86))
	for i in 6:
		_disc(ic, a + dir * (14.8 + i * 0.75), 1.9 - i * 0.3, Color(0.95, 0.4, 0.66))


## Disque plein, bord lissé.
static func _disc(ic: Icon, at: Vector2, radius: float, c: Color) -> void:
	ic.draw_circle(_at(ic, at), radius * ic._k, c, true, -1.0, true)


## Trait lissé de a à b, large de width, bouts ronds.
static func _bar(ic: Icon, a: Vector2, b: Vector2, width: float, c: Color) -> void:
	ic.draw_line(_at(ic, a), _at(ic, b), c, width * ic._k, true)
	for p in [a, b]:
		_disc(ic, p, width / 2, c)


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


## Deux dés, l'un derrière l'autre : faces arrondies, points sombres (trois, puis cinq devant).
static func _dice(ic: Icon) -> void:
	for d in [[Vector2(0, -15), 16.0, [Vector2(3.8, -11.2), Vector2(8, -7), Vector2(12.2, -2.8)]],
			[Vector2(-15, -5), 18.0, [Vector2(-11, -1), Vector2(-1, -1), Vector2(-6, 4), Vector2(-11, 9), Vector2(-1, 9)]]]:
		_box(ic, Rect2(d[0], Vector2(d[1], d[1])), 3.5, Color(0.95, 0.95, 0.93))
		for p in d[2]:
			_disc(ic, p, 1.8, INK)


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
