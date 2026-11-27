class_name RoombotRoute
extends RefCounted
## Routes des Roombots autour du carré des croix au sol (Roombots.paths) : jamais au travers, contourné par le coin le
## plus court ; un robot pris dedans en sort par le bord le plus proche, à la route ou d'un saut (RoombotEscape).

var half := 0.0  # demi-côté du carré interdit à l'axe d'un robot (croix + son rayon)
var room := 0.0  # demi-côté de la salle


## Prochain point de passage de p vers goal (xz de l'étage) : jamais au travers du carré des croix ; il le contourne
## par le coin le plus court, et s'il se retrouve dedans (largué, éjecté), il en sort par le bord le plus proche.
func route(p: Vector2, goal: Vector2) -> Vector2:
	var edge := room - Roombot.RADIUS - 0.03  # au contact des murs, pas au travers : il aspire jusqu'à leur pied
	goal = goal.clamp(Vector2(-edge, -edge), Vector2(edge, edge))
	if absf(p.x) < half and absf(p.y) < half:
		return _edge(p, half + 0.6)
	if absf(goal.x) < half and absf(goal.y) < half:  # au bord du carré, au plus près
		goal = _edge(goal, half)
	if not _crosses(p, goal):
		return goal
	var best := goal
	var length := INF
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var c := Vector2(sx, sy) * (half + 0.7)
			if _crosses(p, c):
				continue
			var l := p.distance_to(c) + c.distance_to(goal)
			if l < length:
				length = l
				best = c
	return best


## Bien dans le carré des croix (pris dans la grille), pas seulement à son bord.
func inside(p: Vector2) -> bool:
	return absf(p.x) < half - 0.3 and absf(p.y) < half - 0.3


## Où sauter pour sortir du carré des croix.
func exit(p: Vector2) -> Vector2:
	return _edge(p, half + 0.8)


## Point du bord du carré de demi-côté h le plus proche de p (pris dedans).
static func _edge(p: Vector2, h: float) -> Vector2:
	if absf(p.x) > absf(p.y):
		return Vector2(h if p.x >= 0.0 else -h, p.y)
	return Vector2(p.x, h if p.y >= 0.0 else -h)


## Le segment a-b passe dans le carré interdit (Liang-Barsky).
func _crosses(a: Vector2, b: Vector2) -> bool:
	var h := half - 0.02
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for axis in 2:
		if absf(d[axis]) < 0.00001:
			if absf(a[axis]) >= h:
				return false
			continue
		var ta := (-h - a[axis]) / d[axis]
		var tb := (h - a[axis]) / d[axis]
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
		if t0 >= t1:
			return false
	return true
