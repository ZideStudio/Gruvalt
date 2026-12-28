class_name IconFuse
extends RefCounted
## Fusibles de l'inventaire (Icon "fuse_burnt", "fuse_good") : cartouche couchée en biais, culots
## d'acier, corps gris ; le grillé : rouge contre les culots, puis très noir, gris au milieu (comme FuseHolder.cartridge).

const GREY := Color(0.62, 0.63, 0.64)
const STEEL := Color(0.78, 0.8, 0.84)
const INK := Color(0.05, 0.05, 0.06, 0.9)


static func draw(ic: Icon, kind: String) -> void:
	var fuse := kind.trim_prefix("fuse_")
	var a := Vector2(-12, 9)  # un bout, en bas à gauche ; l'autre en haut à droite
	var d := Vector2(1, -0.75).normalized()
	var n := Vector2(-d.y, d.x)
	var long := 30.0
	var half := 4.5
	var strip := func(s0: float, s1: float, hw: float) -> Array:
		return [a + d * s0 + n * hw, a + d * s1 + n * hw, a + d * s1 - n * hw, a + d * s0 - n * hw]
	ic._poly(strip.call(-1.0, long + 1.0, half + 1.5), INK)  # contour
	ic._poly(strip.call(4.0, long - 4.0, half), GREY)
	ic._poly(strip.call(4.0, long - 4.0, -half * 0.35), GREY.darkened(0.25))
	if fuse == "burnt":
		for s in [[4.0, 6.5, true], [6.5, 10.0, false], [long - 6.5, long - 4.0, true], [long - 10.0, long - 6.5, false]]:
			ic._poly(strip.call(s[0], s[1], half), FuseHolder.HOT if s[2] else FuseHolder.CHAR)
	for s in [[0.0, 4.0], [long - 4.0, long]]:  # culots
		ic._poly(strip.call(s[0], s[1], half + 0.8), STEEL)
		ic._poly(strip.call(s[0], s[1], -(half + 0.8) * 0.3), STEEL.darkened(0.3))
