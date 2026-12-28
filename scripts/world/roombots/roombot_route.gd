class_name RoombotRoute
extends RefCounted
## Routes des Roombots autour du carré des croix au sol (Roombots.paths) : jamais au travers, contourné par un coin, ou
## deux voisins quand le but est en face (un seul coin le laissait masqué : le robot s'y arrêtait pour de bon) ; un
## robot pris dedans en sort par le bord le plus proche, à la route ou d'un saut (RoombotEscape).

const AROUND := 0.7  # recul des coins de passage hors du carré (m)
const REACHED := 0.3  # coin atteint : il vise ce qui le suit (m)

var half := 0.0  # demi-côté du carré interdit à l'axe d'un robot (croix + son rayon)
var room := 0.0  # demi-côté de la salle


## Prochain point de passage de p vers goal (xz de l'étage) : jamais au travers du carré des croix ; s'il se retrouve
## dedans (largué, éjecté), il en sort par le bord le plus proche.
func route(p: Vector2, goal: Vector2) -> Vector2:
	if _in(p, half):
		return _edge(p, half + 0.6)
	return _plan(p, _aim(goal))[0]


## Longueur du trajet de p à goal, contournement compris (choix des pépites : RoombotBrain).
func length(p: Vector2, goal: Vector2) -> float:
	goal = _aim(goal)
	if _in(p, half):
		var out := _edge(p, half + 0.6)
		return p.distance_to(out) + _plan(out, goal)[1]
	return _plan(p, goal)[1]


## Bien dans le carré des croix (pris dans la grille), pas seulement à son bord.
func inside(p: Vector2) -> bool:
	return _in(p, half - 0.3)


## Où sauter pour sortir du carré des croix.
func exit(p: Vector2) -> Vector2:
	return _edge(p, half + 0.8)


## But ramené dans la salle (au contact des murs, pas au travers : il aspire jusqu'à leur pied), et au bord du carré
## s'il est dedans.
func _aim(goal: Vector2) -> Vector2:
	var edge := room - Roombot.RADIUS - 0.03
	goal = goal.clamp(Vector2(-edge, -edge), Vector2(edge, edge))
	return _edge(goal, half) if _in(goal, half) else goal


## [prochain point, longueur totale] de p (hors du carré) à goal : direct, sinon par le coin le plus court ; un coin
## atteint cède la place à ce qui le suit.
func _plan(p: Vector2, goal: Vector2) -> Array:
	if not _crosses(p, goal):
		return [goal, p.distance_to(goal)]
	var best := _edge(p, half + AROUND)
	var length := INF
	var c0 := minf(half + AROUND, room - Roombot.RADIUS - 0.03)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var c := Vector2(sx, sy) * c0
			var reached := p.distance_to(c) < REACHED
			if not reached and _crosses(p, c):
				continue
			var tail := _tail(c, goal)
			var l: float = p.distance_to(c) + tail[1]
			if l < length:
				length = l
				best = tail[0] if reached else c
	return [best, length if length < INF else p.distance_to(goal)]


## [point qui suit le coin c, longueur de c à goal] : goal s'il est en vue, sinon par un coin voisin (même côté).
func _tail(c: Vector2, goal: Vector2) -> Array:
	if not _crosses(c, goal):
		return [goal, c.distance_to(goal)]
	var out := [goal, INF]
	for c2 in [Vector2(-c.x, c.y), Vector2(c.x, -c.y)]:
		if not _crosses(c2, goal):
			var l: float = c.distance_to(c2) + c2.distance_to(goal)
			if l < out[1]:
				out = [c2, l]
	return out


static func _in(p: Vector2, h: float) -> bool:
	return absf(p.x) < h and absf(p.y) < h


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
