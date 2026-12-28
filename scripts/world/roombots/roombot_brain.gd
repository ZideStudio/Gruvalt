class_name RoombotBrain
extends RefCounted
## Choix des pépites des Roombots (Roombots.brain) selon l'intelligence, cumulative : 0, un tas au hasard ; 1, la plus
## proche en distance réelle, détour des croix compris (RoombotRoute.length) ; 2, jamais celle qu'un autre vise ; 3,
## les précieuses et les tas denses d'abord ; 4, presque plein, ce qui est sur le chemin du collecteur, sinon il rentre
## se vider. Cibles rangées dans une grille, relevée par tranches (Roombots) : la recherche part de la case du robot
## et s'arrête dès qu'aucune case plus loin ne peut faire mieux. Une cible n'est remplacée que par une nettement
## meilleure (plus de valse entre deux pépites).

const CELL := 2.0  # côté d'une case de la grille (m)
const HEAP := 2  # tas de l'intelligence 0 : côté en cases
const STICK := 0.8  # une nouvelle cible doit faire mieux que ce rapport du score de l'actuelle
const PACK := 6  # pépites d'une case au-delà desquelles un tas ne compte pas plus (intelligence 3)
const DENSE := 0.1  # poids de chaque voisine dans la case (intelligence 3)
const NEARLY := 0.25  # part de la capacité restante sous laquelle il ramasse en rentrant (intelligence 4)
const DETOUR_MAX := 6.0  # détour au-delà duquel, presque plein, il rentre se vider (m, intelligence 4)
const ALONG := 0.25  # sur le chemin du retour : d'abord les plus proches (intelligence 4)

var fleet: Roombots
var grid := {}  # case -> [[Fragment, xz de l'étage, poids de la valeur], ...] : dernier relevé complet
var claims := {}  # pépite -> robot qui la vise (intelligence 2 et plus)
var _top := 1.0  # plus grand poids de valeur du relevé : borne de la recherche
var _next := {}
var _next_top := 1.0


static func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


static func _value(f: Fragment) -> float:
	return 1.0 + 0.6 * log(maxf(f.value, 1.0))


## Pépite visable relevée (Roombots, par tranches).
func add(f: Fragment, at: Vector2) -> void:
	var k := cell(at)
	var e := [f, at, _value(f)]
	if _next.has(k):
		_next[k].append(e)
	else:
		_next[k] = [e]
	_next_top = maxf(_next_top, e[2])


## Relevé complet : il remplace le précédent.
func swap() -> void:
	grid = _next
	_top = _next_top
	_next = {}
	_next_top = 1.0


func clear() -> void:
	grid = {}
	_next = {}
	_next_top = 1.0


## Une cible relevée autour de p : sans elle, rien à aspirer (Roombot._collect).
func near(p: Vector2) -> bool:
	var c := cell(p)
	for i in range(-1, 2):
		for j in range(-1, 2):
			if grid.has(c + Vector2i(i, j)):
				return true
	return false


## Pépite à viser par b, en p ; null : rien (presque plein, intelligence 4 : il rentre se vider).
func pick(b: Roombot, p: Vector2) -> Fragment:
	var level := int(GameState.value("roombot_brain"))
	var best := _heap(b, p) if level == 0 else _best(b, p, level)
	if b.target and b.target != best and claims.get(b.target) == b:
		claims.erase(b.target)
	if best and level >= 2:
		claims[best] = b
	return best


func _best(b: Roombot, p: Vector2, level: int) -> Fragment:
	var held := fleet.w.player.held
	var now := Time.get_ticks_msec()
	var cap := b.capacity()
	var home := level >= 4 and cap - b.contents.size() <= ceili(cap * NEARLY)
	var dump := fleet.dump_spot()
	var base := fleet.paths.length(p, dump) if home else 0.0
	var bound := _top * (1.0 + DENSE * PACK) if level >= 3 else 1.0
	var best: Fragment = null
	var score := INF
	var t := b.target
	if t and fleet.takes(t, Engine.get_physics_frames()) and not b.escape.banned(t, now) and (level < 2 or _mine(t, b)):
		var at := fleet.where(t)
		var keep := _score(p, at, _weight(t, at, level), home, dump, base)
		if keep < INF:
			best = t
			score = keep * STICK
	var c := cell(p)
	var reach := ceili(fleet.room * 2.0 / CELL) + 1
	if home:  # au-delà de l'ellipse p-collecteur, le détour dépasse DETOUR_MAX
		reach = mini(reach, ceili((base + DETOUR_MAX + p.distance_to(dump)) / 2.0 / CELL) + 1)
	var seen := 0
	for r in reach + 1:
		if seen >= grid.size() or not home and (r - 1) * CELL / bound >= score:
			break
		for k in _ring(c, r):
			var list = grid.get(k)
			if list == null:
				continue
			seen += 1
			var dense := 1.0 + DENSE * mini(list.size() - 1, PACK) if level >= 3 else 1.0
			for e in list:
				var f: Fragment = e[0]
				if f == t or not f.active or f in held or b.escape.banned(f, now) or level >= 2 and not _mine(f, b):
					continue
				var at: Vector2 = e[1]
				var wt: float = e[2] * dense if level >= 3 else 1.0
				var low := p.distance_to(at)  # à vol d'oiseau : borne basse du trajet réel
				if home:
					var detour := low + at.distance_to(dump) - base
					if detour > DETOUR_MAX:
						continue
					low = maxf(detour, 0.0) + ALONG * low
				if low / wt >= score:
					continue
				var s := _score(p, at, wt, home, dump, base)
				if s < score:
					score = s
					best = f
	return best


## Coût de at depuis p, divisé par son poids : trajet réel ; en rentrant (home), détour par rapport au chemin du
## collecteur (INF au-delà de DETOUR_MAX).
func _score(p: Vector2, at: Vector2, wt: float, home: bool, dump: Vector2, base: float) -> float:
	var d := fleet.paths.length(p, at)
	if not home:
		return d / wt
	var detour := d + fleet.paths.length(at, dump) - base
	return INF if detour > DETOUR_MAX else (maxf(detour, 0.0) + ALONG * d) / wt


func _weight(f: Fragment, at: Vector2, level: int) -> float:
	if level < 3:
		return 1.0
	var list = grid.get(cell(at))
	return _value(f) * (1.0 + DENSE * mini((list.size() if list else 1) - 1, PACK))


## Intelligence 0 : un tas au hasard (gardé tant qu'il en reste), la plus proche dedans, à vol d'oiseau.
func _heap(b: Roombot, p: Vector2) -> Fragment:
	var heaps := {}
	for k in grid:
		heaps[Vector2i(floori(k.x / float(HEAP)), floori(k.y / float(HEAP)))] = true
	var held := fleet.w.player.held
	var now := Time.get_ticks_msec()
	while not heaps.is_empty():
		if not heaps.has(b.cluster):
			b.cluster = heaps.keys().pick_random()
		var best: Fragment = null
		var score := INF
		for i in HEAP:
			for j in HEAP:
				for e in grid.get(b.cluster * HEAP + Vector2i(i, j), []):
					var f: Fragment = e[0]
					var s := p.distance_squared_to(e[1])
					if s < score and f.active and not f in held and not b.escape.banned(f, now):
						score = s
						best = f
		if best:
			return best
		heaps.erase(b.cluster)
	return null


func _mine(f: Fragment, b: Roombot) -> bool:
	var owner: Roombot = claims.get(f)
	return owner == null or owner == b or not is_instance_valid(owner) or owner.target != f


## Cases à distance r (en cases, carré) de c.
static func _ring(c: Vector2i, r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if r == 0:
		out.append(c)
		return out
	for i in range(-r, r + 1):
		out.append(c + Vector2i(i, -r))
		out.append(c + Vector2i(i, r))
	for j in range(-r + 1, r):
		out.append(c + Vector2i(-r, j))
		out.append(c + Vector2i(r, j))
	return out
