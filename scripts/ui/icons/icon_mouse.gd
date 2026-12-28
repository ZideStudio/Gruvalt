class_name IconMouse
extends RefCounted
## Souris en pixels, vue de dessus, le bouton lié allumé en orange : gauche, droit, molette ; molette vers le haut / le
## bas (flèche à droite) ; boutons latéraux avant / arrière (flèche à gauche). Remplace « Clic gauche » & co. partout où
## une touche s'affiche (Settings.key_label rend le jeton « {mouse:n} », UiKit le dessine ; Icon "mouse_n"). Bouton à
## maintenir (« {mouse:n:hold} », Icon "mouse_n:hold") : un petit chrono orange en bas à droite.

const SHOWN := [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
		MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]
const BODY := Color(0.82, 0.83, 0.85)
const SHADE := Color(0.6, 0.61, 0.64)
const INK := Color(0.08, 0.08, 0.1)
const LIT := Color(0.95, 0.68, 0.3)  # UiKit.ACCENT


## Dessinée pour une boîte de 34 px de centre o, à l'échelle k.
static func paint(ci: CanvasItem, o: Vector2, k: float, button: int, hold := false) -> void:
	ci.draw_set_transform(o + Vector2(1.5, 0) * k, 0.0, Vector2(k, k))  # décalée : place des boutons latéraux
	var lit := func(b: int) -> Color: return LIT if button == b else BODY
	# Cerne sombre (corps et boutons latéraux), pour se lire sur tout fond.
	_chamfer(ci, Rect2(-10.5, -15.5, 21, 31), 3, INK)
	ci.draw_rect(Rect2(-13.5, -5.5, 4, 14), INK)
	# Corps aux coins coupés, bas ombré.
	_chamfer(ci, Rect2(-9, -14, 18, 28), 3, BODY)
	ci.draw_rect(Rect2(-9, 8, 18, 3), SHADE)
	ci.draw_rect(Rect2(-6, 11, 12, 3), SHADE)
	# Boutons gauche et droit, séparés par un trait.
	_chamfer(ci, Rect2(-9, -14, 9, 12), 3, lit.call(MOUSE_BUTTON_LEFT), true)
	_chamfer(ci, Rect2(0, -14, 9, 12), 3, lit.call(MOUSE_BUTTON_RIGHT), true)
	ci.draw_rect(Rect2(-0.75, -14, 1.5, 12), INK)
	ci.draw_rect(Rect2(-9, -2.75, 18, 1.5), INK)
	# Molette dans sa fente.
	var wheel := button in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	ci.draw_rect(Rect2(-2.5, -12, 5, 8), INK)
	ci.draw_rect(Rect2(-1.5, -11, 3, 6), LIT if wheel else SHADE)
	ci.draw_rect(Rect2(-1.5, -9, 3, 1), INK if wheel else SHADE.darkened(0.3))
	# Boutons latéraux, côté pouce : avant en haut, arrière en bas.
	ci.draw_rect(Rect2(-12.5, -4.5, 3, 5), LIT if button == MOUSE_BUTTON_XBUTTON2 else SHADE)
	ci.draw_rect(Rect2(-12.5, 2.5, 3, 5), LIT if button == MOUSE_BUTTON_XBUTTON1 else SHADE)
	match button:
		MOUSE_BUTTON_XBUTTON2:
			_arrow(ci, Vector2(-15.5, -6), -1)
		MOUSE_BUTTON_XBUTTON1:
			_arrow(ci, Vector2(-15.5, 9), 1)
		MOUSE_BUTTON_WHEEL_UP:
			_arrow(ci, Vector2(12.5, -11), -1)
		MOUSE_BUTTON_WHEEL_DOWN:
			_arrow(ci, Vector2(12.5, -3), 1)
	if hold:
		_clock(ci, Vector2(11, 10))
	ci.draw_set_transform(Vector2.ZERO)


## Chrono de pixels (clic maintenu) : cadran orange cerné, aiguilles sombres à midi et trois heures.
static func _clock(ci: CanvasItem, c: Vector2) -> void:
	_chamfer(ci, Rect2(c - Vector2(5.5, 5.5), Vector2(11, 11)), 2, INK)
	_chamfer(ci, Rect2(c - Vector2(4, 4), Vector2(8, 8)), 2, LIT)
	ci.draw_rect(Rect2(c.x - 0.75, c.y - 3, 1.5, 3.5), INK)
	ci.draw_rect(Rect2(c.x - 0.75, c.y - 0.75, 3, 1.5), INK)


## Pavé aux coins coupés (pixel-art) ; top : seuls les coins du haut, côté extérieur (les boutons).
static func _chamfer(ci: CanvasItem, r: Rect2, cut: float, c: Color, top := false) -> void:
	if top:
		var outer := r.position.x < 0  # bouton gauche : coin à gauche ; droit : à droite
		ci.draw_rect(Rect2(r.position + Vector2(0, cut), r.size - Vector2(0, cut)), c)
		ci.draw_rect(Rect2(r.position + Vector2(cut if outer else 0.0, 0), Vector2(r.size.x - cut, cut)), c)
		return
	ci.draw_rect(Rect2(r.position + Vector2(0, cut), r.size - Vector2(0, cut * 2)), c)
	ci.draw_rect(Rect2(r.position + Vector2(cut, 0), r.size - Vector2(cut * 2, 0)), c)


## Flèche orange cernée, vers le haut (dir −1) ou le bas (1).
static func _arrow(ci: CanvasItem, tip: Vector2, dir: int) -> void:
	for pass_k in 2:
		var g := 1.2 if pass_k == 0 else 0.0
		var base := tip.y - dir * (4.0 + g * 0.5)
		ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, dir * g), Vector2(tip.x - 3.0 - g, base),
				Vector2(tip.x + 3.0 + g, base)]), INK if pass_k == 0 else LIT)
