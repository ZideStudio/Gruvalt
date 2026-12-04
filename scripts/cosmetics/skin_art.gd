class_name SkinArt
extends Control
## Aperçu dessiné d'un skin (Cosmetics) : un outil, son icône à ses couleurs (Icon) ; la salle, un pan de mur et son
## collecteur aux couleurs du skin, avec son motif ; l'ascenseur, la cabine vue de face, portes ouvertes, et son décor.
## Animations de déploiement : DeployArt.
## Dessiné pour une boîte de 48 × 34, mis à l'échelle.

const WALL := Color(0.42, 0.4, 0.4)
const GOLD := Color(1, 0.8, 0.35)

var slot := "room"
var id := "concrete"
var _k := 1.0
var _o := Vector2.ZERO


func _init(s := "room", i := "concrete") -> void:
	slot = s
	id = i
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(48, 34)
	if slot in SkinPalettes.TOOLS:
		var icon := Icon.new(slot)
		icon.skin = id
		add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(_o + Vector2(x, y) * _k, Vector2(w, h) * _k), c)


func _poly(points: Array, c: Color) -> void:
	var p := PackedVector2Array()
	for v in points:
		p.append(_o + v * _k)
	draw_colored_polygon(p, c)


## Œuf (ou ovale) de centre at, demi-largeur rx, rayé d'une bande stripe.
func _egg(at: Vector2, rx: float, c: Color, stripe := Color.TRANSPARENT) -> void:
	var pts := []
	for k in 16:
		var a := TAU * k / 16.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * rx * (1.35 if sin(a) < 0 else 1.15)))
	_poly(pts, c)
	if stripe.a > 0:
		_rect(at.x - rx * 0.95, at.y - rx * 0.2, rx * 1.9, rx * 0.4, stripe)


## Gerbe de feu d'artifice : rayons autour de at.
func _burst(at: Vector2, r: float, c: Color) -> void:
	for k in 8:
		var d := Vector2.from_angle(TAU * k / 8.0)
		draw_line(_o + (at + d * r * 0.35) * _k, _o + (at + d * r) * _k, c, maxf(1.0, _k * 0.9))


func _draw() -> void:
	_k = minf(size.x / 48.0, size.y / 34.0)
	_o = size / 2
	if id == "forge" and slot in SkinPalettes.TOOLS:  # Forgé : son aura de feu, derrière l'icône
		DeployArt.glow(self, _o, 17.0 * _k, 0.8, "fire", 0.0)
	if slot == "elevator":
		_cabin()
		return
	if slot != "room":
		return
	var wall: Color = {"newyear": Color(0.3, 0.27, 0.34), "halloween": Color(0.28, 0.25, 0.29)}.get(id, WALL)
	var pal := CollectorSkins.palette(id)
	var hull: Color = pal.hull
	var trim: Color = pal.trim
	_rect(-24, -17, 48, 26, wall)
	_rect(-24, 9, 48, 8, wall.darkened(0.2))
	# Collecteur : conduit à bagues, capot, carcasse à montants, bandes du linteau, gueule cadrée, voyant.
	_rect(-13.5, -17, 3, 10, hull)
	for y in [-15.0, -12.0]:
		_rect(-14.5, y, 5, 1, trim)
	_rect(-21, -7.5, 18, 1.5, trim)
	_rect(-20, -6, 16, 15, hull)
	_rect(-12.2, -6, 0.4, 3, hull.darkened(0.35))
	for x in [-20.6, -4.6]:
		_rect(x, -6, 1.2, 15, trim)
	_rect(-18.8, -4.6, 13.6, 1.4, Color(0.97, 0.95, 0.9) if pal.hazard[0] == "candy" else Color(0.04, 0.04, 0.045))
	for k in 7:
		_rect(-18.8 + k * 2, -4.6, 1, 1.4, pal.hazard[1])
	_rect(-16.8, -0.8, 9.6, 7.6, trim)
	_rect(-16, 0, 8, 6, Color(1, 0.55, 0.1) if id == "halloween" else Color(0.02, 0.02, 0.025))
	_rect(-12.5, 7.2, 1, 0.8, CollectorModel.LEDS[0])
	_rect(-21, 8.6, 18, 0.8, Color(0.09, 0.09, 0.1))
	match id:
		"christmas":
			_rect(-21, -8.5, 18, 1.5, Color(0.97, 0.95, 0.9))  # glaçage
			for k in 7:
				_egg(Vector2(-21 + k * 7, -15), 1.1, [Color(1, 0.2, 0.15), Color(0.2, 0.9, 0.3), GOLD, Color(0.3, 0.5, 1)][k % 4])
			for t in 3:
				_poly([Vector2(9, -12 + t * 5), Vector2(3 - t * 1.5, -5 + t * 5), Vector2(15 + t * 1.5, -5 + t * 5)], Color(0.1, 0.45, 0.2))
			_rect(8, 8, 2, 2, Color(0.35, 0.22, 0.1))
			_egg(Vector2(9, -13), 1.4, GOLD)
			_rect(17, 4, 5, 5, Color(0.85, 0.15, 0.15))
			_rect(19, 4, 1, 5, GOLD)
		"newyear":
			_burst(Vector2(6, -8), 6, GOLD)
			_burst(Vector2(17, -3), 5, Color(1, 0.3, 0.8))
			_burst(Vector2(14, -13), 3.5, Color(0.4, 0.9, 1))
		"easter":
			_egg(Vector2(6, -5), 3, Color(1, 0.65, 0.75), Color(1, 1, 1, 0.8))
			_egg(Vector2(15, -1), 3, Color(0.6, 0.95, 0.75), Color(1, 0.85, 0.4))
			_egg(Vector2(19, -10), 2.5, Color(1, 0.92, 0.45), Color(0.65, 0.6, 1))
			for k in 3:
				_egg(Vector2(-17 + k * 5, -7.5), 1.2, [Color(0.65, 0.6, 1), Color(1, 0.65, 0.75), Color(0.6, 0.95, 0.75)][k])
		"halloween":
			_poly([Vector2(-17, -4), Vector2(-13, -4), Vector2(-15, -1)], Color(0.05, 0.02, 0.0))
			_poly([Vector2(-11, -4), Vector2(-7, -4), Vector2(-9, -1)], Color(0.05, 0.02, 0.0))
			var bat := Color(0.06, 0.05, 0.07)
			_poly([Vector2(6, -11), Vector2(11, -9), Vector2(13, -11), Vector2(15, -9), Vector2(20, -11), Vector2(17, -6),
				Vector2(13, -7), Vector2(9, -6)], bat)
			_egg(Vector2(14, 5), 3.5, Color(0.95, 0.5, 0.08))
			_rect(13.5, 0, 1, 2, Color(0.2, 0.4, 0.1))
		"neon":
			_rect(-24, -16, 48, 1, NeonRoom.BLUE)
			_rect(-24, 8, 48, 1, NeonRoom.CYAN)
			_rect(2, -12, 1, 17, NeonRoom.BLUE)
			_rect(20, -12, 1, 17, NeonRoom.BLUE)


## Cabine vue de face : encadrement, fond clair, portes vitrées ouvertes, écran ; puis le décor du skin.
func _cabin() -> void:
	var steel := Color(0.55, 0.57, 0.6)
	_rect(-24, -17, 48, 34, WALL)
	_rect(-15, -16, 30, 32, steel)
	_rect(-13, -14, 26, 28, Color(0.86, 0.86, 0.84))
	_rect(-13, 11, 26, 3, Color(0.4, 0.42, 0.45))
	for s in [-1, 1]:
		_rect(-13 if s < 0 else 8, -12, 5, 23, Color(0.6, 0.8, 0.9, 0.55))
	_rect(-4, -13, 8, 3, Color(0.05, 0.05, 0.06))
	_rect(-1, -12.5, 2, 2, Color(1, 0.3, 0.2))
	match id:
		"christmas":
			for k in 9:
				_egg(Vector2(-12 + k * 3, -13), 0.8, ChristmasRoom.BULBS[k % 4])
			for k in 10:
				var a := TAU * k / 10.0
				_egg(Vector2(-6, 0) + Vector2(cos(a), sin(a)) * 3, 1.0, ChristmasRoom.GREEN)
			_egg(Vector2(-6, 3), 0.8, Color(0.85, 0.12, 0.12))
		"newyear":
			for k in 4:
				var x := -10.0 + k * 6.5
				for j in 5:
					_rect(x + (j % 2), -13 + j * 2, 1, 2, NewYearRoom.CONFETTI[k])
			for k in 12:
				_rect(-12 + k * 2.1, 12 + (k % 2), 1, 1, NewYearRoom.CONFETTI[k % 5])
		"easter":
			for k in 8:
				_poly([Vector2(-12 + k * 3.2, -13), Vector2(-9.6 + k * 3.2, -13), Vector2(-10.8 + k * 3.2, -10)], EasterRoom.PASTEL[k % 5])
			for k in 3:
				_egg(Vector2(-9 + k * 9, 10), 1.6, EasterRoom.PASTEL[k + 1])
		"halloween":
			for s in [-1, 1]:
				for k in 3:
					draw_line(_o + Vector2(s * 13, -14) * _k, _o + Vector2(s * (13 - 6 + k * 2.5), -14 + (k + 1) * 2.4) * _k, Color(0.95, 0.95, 0.95), maxf(1.0, _k * 0.5))
			_egg(Vector2(-8, 9), 3, Color(1, 0.5, 0.08))
			_rect(-9.5, 8, 1, 1, Color(1, 0.8, 0.2))
			_rect(-7.5, 8, 1, 1, Color(1, 0.8, 0.2))
		"neon":
			for s in [-1, 1]:
				_rect(s * 13 - (1 if s > 0 else 0), -14, 1, 28, NeonRoom.CYAN)
			_rect(-13, -14, 26, 1, NeonRoom.BLUE)
