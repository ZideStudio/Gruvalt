class_name IconNeeds
extends RefCounted
## Icônes des besoins vitaux (Icon, voir Needs) : "food" (panini), "drink" (goutte), "sleep" (Z), "bladder" (vessie),
## "bowel" (intestin) ; "panini" (le sandwich long, dans l'inventaire) ; "stats" (courbe qui monte, onglet des statistiques). Tracés lissés, de la couleur propre au besoin (BoardNeeds la reprend pour la jauge).

const COLORS := {
	"food": Color(0.95, 0.66, 0.25),
	"drink": Color(0.35, 0.7, 1.0),
	"sleep": Color(0.62, 0.55, 1.0),
	"bladder": Color(0.95, 0.85, 0.3),
	"bowel": Color(0.82, 0.5, 0.42),
	"panini": Color(0.9, 0.66, 0.3),
	"stats": Color(0.55, 0.9, 0.6),
}
const INK := Color(0.1, 0.09, 0.1, 0.85)


static func draw(ic: Icon, kind: String) -> void:
	var c: Color = COLORS[kind]
	match kind:
		"food":  # panini : pain du dessus bombé et grillé, garniture, pain du dessous
			ic._rect(-14, 3, 28, 7, c.darkened(0.15))
			ic._rect(-14, -1, 28, 4, Color(0.45, 0.78, 0.3))
			ic._rect(-14, -10, 28, 9, c)
			ic._rect(-10, -12, 20, 3, c)
			for x in [-8, 0, 8]:
				ic._line([Vector2(x - 2, -9), Vector2(x + 2, -3)], c.darkened(0.45), 1.6)
		"drink":  # goutte
			ic._poly([Vector2(0, -15), Vector2(-9, 2), Vector2(9, 2)], c)
			_disc(ic, Vector2(0, 5), 9.5, c)
			_disc(ic, Vector2(-3.5, 3), 2.2, Color(1, 1, 1, 0.55))
		"sleep":  # un grand Z et un petit
			ic._line([Vector2(-11, -12), Vector2(1, -12), Vector2(-11, 1), Vector2(1, 1)], c, 4.0)
			ic._line([Vector2(4, 4), Vector2(11, 4), Vector2(4, 12), Vector2(11, 12)], c, 3.0)
		"bladder":  # poche ronde, col étroit en haut
			ic._rect(-2.5, -15, 5, 8, c.darkened(0.2))
			_disc(ic, Vector2(0, 3), 11.0, c)
			_disc(ic, Vector2(-4, 0), 2.5, Color(1, 1, 1, 0.45))
		"panini":  # long sandwich arrondi : pain du dessus rayé, garniture qui dépasse, pain du dessous
			_bar(ic, Vector2(-11, 5), Vector2(11, 5), 8.0, c.darkened(0.2))
			ic._line([Vector2(-14, 0.5), Vector2(14, 0.5)], Color(0.4, 0.22, 0.1), 3.0)
			ic._line([Vector2(-13, -1.5), Vector2(13, -1.5)], Color(1.0, 0.8, 0.2), 2.0)
			ic._line([Vector2(-12, 2.2), Vector2(12, 2.2)], Color(0.45, 0.72, 0.3), 2.0)
			_bar(ic, Vector2(-11, -5), Vector2(11, -5), 9.0, c)
			for x in [-7, -1, 5]:
				ic._line([Vector2(x - 1.5, -8), Vector2(x + 1.5, -2)], c.darkened(0.5), 1.4)
		"stats":  # axes et courbe qui monte, pointe de flèche au bout
			ic._line([Vector2(-14, -14), Vector2(-14, 13), Vector2(15, 13)], Color(1, 1, 1, 0.55), 2.0)
			var pts := []
			for i in 13:
				var t := i / 12.0
				pts.append(Vector2(-11.0 + 24.0 * t, 9.0 - 21.0 * t * t * (3.0 - 2.0 * t) - 1.5 * sin(t * 9.0)))
			ic._line(pts, c, 3.0)
			ic._poly([Vector2(14.5, -13), Vector2(8.5, -12.5), Vector2(13.5, -7)], c)
		"bowel":  # intestin : un boyau replié en S
			ic._line([Vector2(-11, -11), Vector2(11, -11), Vector2(11, 0), Vector2(-11, 0), Vector2(-11, 11), Vector2(11, 11)], c, 6.0)


static func _bar(ic: Icon, a: Vector2, b: Vector2, width: float, c: Color) -> void:
	ic.draw_line(ic._o + a * ic._k, ic._o + b * ic._k, c, width * ic._k, true)
	_disc(ic, a, width / 2, c)
	_disc(ic, b, width / 2, c)


static func _disc(ic: Icon, at: Vector2, radius: float, c: Color) -> void:
	ic.draw_circle(ic._o + at * ic._k, radius * ic._k, c, true, -1.0, true)
