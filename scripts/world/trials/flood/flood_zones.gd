class_name FloodZones
extends RefCounted
## Plan de largage de l'inondation, vague après vague : des dalles de 2 m (quatre blocs, RainCeiling en mode keep)
## tombent au centre des cases du plafond, de 3 m : entre deux piles voisines, un mètre de vide à sauter. La pile du
## joueur ne monte jamais d'elle-même ; ses voisines (en ligne droite), si, d'une dalle à la fois, pour qu'il y en ait
## toujours une plus haute à portée de saut quand l'eau approche : il doit changer de pile, encore et encore. Parfois
## (attack), une dalle vise sa pile : annoncée comme les autres, elle le soulève et le projette ; à lui de s'être placé
## pour retomber sur une voisine. Le reste tombe au hasard près de lui, pour d'autres chemins.
## Épreuve commune synchrone (shared) : le même plan pour tous, sans regarder personne : des escaliers qui montent
## depuis le milieu de la salle, la pile la plus haute d'abord, chaque pile toujours accessible depuis le sol (une
## dalle de plus au plus d'une marche à l'autre) ; l'attaque vise une pile au hasard : qui s'y tient est projeté.

const NEAR := 2  # cases autour du joueur où tombe le reste (Chebyshev)
const MAX := 30  # dalles au plus (chacune, quatre blocs à pépites) : au-delà, seulement l'issue et les attaques

var heights := {}  # case -> dalles empilées (posées)
var pending := {}  # case -> dalles annoncées, pas encore posées
var free: Array[int] = []  # cases où une dalle peut tomber (sol libre sous toute la dalle)
var _open := {}  # les mêmes, pour les retrouver vite
var top := 4  # dalles au plus par pile
var n := 1  # cases par côté
var dropped := 0


func _init(w: MineFloor, ceiling: RainCeiling, peak: float) -> void:
	n = ceiling.count
	top = ceili(peak) + 1
	var space := w.get_world_3d().direct_space_state
	for k in ceiling.cells.size():
		var p: Vector3 = ceiling.cells[k].pos
		var ok := true
		for c in [Vector3.ZERO, Vector3(0.9, 0, 0.9), Vector3(-0.9, 0, 0.9), Vector3(0.9, 0, -0.9), Vector3(-0.9, 0, -0.9)]:
			var q := PhysicsRayQueryParameters3D.create(w.level.to_global(p + c + Vector3.UP * 3.0), w.level.to_global(p + c + Vector3.DOWN * 0.2), 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty() or w.level.to_local(hit.position).y > 0.05:
				ok = false
		if ok:
			free.append(k)
			_open[k] = true


func height(k: int) -> int:
	return heights.get(k, 0) + pending.get(k, 0)


## Les cases voisines de k : en ligne droite (diag : aussi en diagonale), libres.
func neighbors(k: int, diag := false) -> Array[int]:
	var out: Array[int] = []
	var i := k / n
	var j := k % n
	for di in [-1, 0, 1]:
		for dj in [-1, 0, 1]:
			if (di == 0 and dj == 0) or (not diag and di != 0 and dj != 0):
				continue
			var a: int = i + di
			var b: int = j + dj
			if a >= 0 and b >= 0 and a < n and b < n and _open.has(a * n + b):
				out.append(a * n + b)
	return out


## Cases de la prochaine vague (zones au plus, toutes au repos) : me, case du joueur (-1 : hors de la grille) ; stand :
## hauteur de ses pieds ; water : niveau de l'eau ; attack : chance de viser sa pile.
func wave(ceiling: RainCeiling, me: int, stand: float, water: float, zones: int, attack: float) -> Array[int]:
	var picks: Array[int] = []
	var idle := func(k: int) -> bool: return ceiling.cells[k].state == RainCeiling.State.IDLE and not k in picks and height(k) < top
	var on := height(me) if me >= 0 and stand > height(me) - 0.4 else 0  # sa pile, s'il est dessus
	var around: Array = neighbors(me) if me >= 0 else []
	if around.is_empty():  # hors de la grille ou cerné de meubles : au plus près du milieu
		around = free.duplicate()
		around.sort_custom(func(a: int, b: int) -> bool: return absi(a / n - n / 2) + absi(a % n - n / 2) < absi(b / n - n / 2) + absi(b % n - n / 2))
		around = around.slice(0, 4)
	if not around.any(func(k: int) -> bool: return height(k) > on) or water > on - 0.8:
		var low := around.filter(func(k: int) -> bool: return height(k) <= on and idle.call(k))
		low.sort_custom(func(a: int, b: int) -> bool: return height(a) > height(b))  # la plus haute d'abord : une marche
		if not low.is_empty():
			picks.append(low[0])
	if me in free and on > 0 and randf() < attack and idle.call(me):
		picks.append(me)
	var spare: Array = free.filter(func(k: int) -> bool: return idle.call(k) and maxi(absi(k / n - me / n), absi(k % n - me % n)) <= NEAR) \
		if me >= 0 else free.filter(func(k: int) -> bool: return idle.call(k))
	spare.shuffle()
	while picks.size() < zones and dropped + picks.size() < MAX and not spare.is_empty():
		var k: int = spare.pop_back()
		if height(k) <= on + 1:
			picks.append(k)
	for k in picks:
		pending[k] = pending.get(k, 0) + 1
	dropped += picks.size()
	return picks


## Vague commune (épreuve synchrone) : zones cases au repos, tirées au hasard de l'épreuve (share), la plus haute d'abord
## (puis à côté d'une pile, puis près du milieu), seulement si toutes les piles restent accessibles depuis le sol.
func shared(ceiling: RainCeiling, share: TrialShare, zones: int, attack: float) -> Array[int]:
	var picks: Array[int] = []
	var idle := func(k: int) -> bool: return ceiling.cells[k].state == RainCeiling.State.IDLE and not k in picks and height(k) < top
	var piles := free.filter(func(k: int) -> bool: return height(k) > 0)
	if share.rng.randf() < attack and not piles.is_empty():  # tiré à chaque vague : le même hasard chez tous
		var k: int = share.any(piles)
		if idle.call(k) and _climbable(k, picks):
			picks.append(k)
	var mid := (n / 2) * n + n / 2
	var score := {}
	for k in free:
		var near := neighbors(k).any(func(o: int) -> bool: return height(o) > 0)
		var far := maxi(absi(k / n - mid / n), absi(k % n - mid % n))
		score[k] = height(k) * 10.0 + (3.0 if near else 0.0) - far * 0.5 + share.rng.randf()
	var order := free.filter(idle)
	order.sort_custom(func(a: int, b: int) -> bool: return score[a] > score[b])
	for k in order:
		if picks.size() >= zones or dropped + picks.size() >= MAX:
			break
		if _climbable(k, picks):
			picks.append(k)
	for k in picks:
		pending[k] = pending.get(k, 0) + 1
	dropped += picks.size()
	return picks


## Une dalle de plus sur k (et sur chacune de picks) laisse-t-elle toutes les piles accessibles depuis le sol ? On monte
## d'une pile à une voisine (en ligne droite) d'une dalle plus haute au plus.
func _climbable(k: int, picks: Array[int]) -> bool:
	if height(k) == 0:  # une pile d'une dalle se monte depuis le sol, et n'en coupe aucune
		return true
	var h := {}
	for c in free:
		h[c] = height(c) + int(c in picks) + int(c == k)
	var seen := {}
	var todo := []
	for c in free:
		if h[c] <= 1:
			seen[c] = true
			todo.append(c)
	while not todo.is_empty():
		var c: int = todo.pop_back()
		for o in neighbors(c):
			if not seen.has(o) and h[o] <= h[c] + 1:
				seen[o] = true
				todo.append(o)
	return seen.size() == free.size()


func placed(k: int) -> void:
	pending[k] = maxi(pending.get(k, 0) - 1, 0)
	heights[k] = heights.get(k, 0) + 1
