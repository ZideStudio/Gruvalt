class_name DinoRun
extends RefCounted
## Course du dino (DinoTrial), dessinée par BoardDino : un dino casqué court sur place, le décor défile vers lui ; des
## blocs de minerai à sauter, des oiseaux à éviter (sauter par-dessus les bas, se baisser sous ceux à hauteur de tête,
## rester au sol sous les hauts). En pixels de l'image (u) ; hauteurs comptées depuis le sol, vers le haut. La vitesse
## croît de speed à top au fil de la course ; les obstacles arrivent à gap.x à gap.y secondes d'intervalle, jamais
## plus larges ou plus hauts qu'un saut ne le permet (marge SLACK), ni plus serrés qu'un vrai saut du joueur. Un choc
## pardonné (lives) n'arrête pas la course ; l'obstacle heurté, pardonné ou non, devient un fantôme (ghost) : pâle, on
## comprend que c'est lui, et il ne touche plus.

const HEIGHT := 72.0  # hauteur de l'image (u)
const GROUND := 58.0  # ligne du sol, depuis le haut (u)
const DINO_X := 26.0  # bord gauche du dino (u)
const STAND := Vector2(18, 20)  # dino debout (u)
const DUCK := Vector2(24, 12)  # baissé
const INSET := 3.0  # boîtes de collision plus petites que les dessins, sauf côté sol (u)
const JUMP := 210.0  # élan du saut (u/s)
const GRAVITY := 640.0  # (u/s²) : saut de 34 u, 0,66 s en l'air (moins qu'un saut du joueur)
const DIVE := 3.0  # gravité × en se baissant en l'air : il retombe vite
const BLOCK := 12.0  # côté d'un bloc de minerai (u)
const BIRD := Vector2(16, 12)
const BIRD_Y := [3.0, 12.0, 24.0]  # bas des oiseaux : à sauter, à éviter baissé, à laisser passer debout
const BIRD_ODDS := [0.35, 0.45, 0.2]
const FIRST_BIRD := 4.0  # pas d'oiseau avant (s)
const SLACK := 0.12  # marge de temps minimale pour réussir un saut (s)
const REVIVE := 1.0  # obstacles balayés devant le dino qui se relève (s de course)
const LEAD := 1.0  # avant le premier obstacle, qui part du bord droit (s)
const FLASH := 0.2  # image inversée au choc (s)

var width := 288.0  # largeur de l'image (u)
var length := 30.0  # durée à tenir (s)
var speed := 90.0  # vitesse au départ (u/s)
var top := 120.0  # vitesse à la fin
var gap := Vector2(1.2, 2.2)  # intervalle entre deux obstacles (s)
var birds := 0.3  # part d'oiseaux
var time := 0.0  # écoulé (s)
var scroll := 0.0  # distance parcourue (u) : le décor et les pas
var y := 0.0  # hauteur du dino (u)
var vy := 0.0
var ducking := false
var dead := false
var lives := 0  # chocs encore pardonnés
var flash := 0.0  # reste de l'image inversée (s)
var obstacles := []  # dictionnaires : x, y, w, h (u), bird, cols, rows, seed, ghost (déjà heurté)
var _next := 0.0  # distance avant le prochain obstacle (u)
var rng := RandomNumberGenerator.new()  # hasard des obstacles : celui de l'épreuve (en groupe, les mêmes pour tous)


func start() -> void:
	_next = speed * LEAD


## En groupe, perdu : le dino se relève, les obstacles proches balayés (REVIVE s de course devant lui).
func revive() -> void:
	dead = false
	lives = -1  # déjà perdu : plus de cœur (BoardDino)
	var clear := DINO_X + pace() * REVIVE
	obstacles = obstacles.filter(func(o): return o.x > clear)


func pace() -> float:
	return lerpf(speed, top, minf(time / length, 1.0))


## Une image ; true si le dino vient de heurter un obstacle (pardonné, ou il est à terre : dead).
func step(delta: float, jump: bool, duck: bool) -> bool:
	flash = maxf(flash - delta, 0.0)
	if dead:
		return false
	time += delta
	var v := pace()
	var dx := v * delta
	scroll += dx
	if jump and y <= 0.0:
		vy = JUMP
	if y > 0.0 or vy > 0.0:
		vy -= GRAVITY * (DIVE if duck else 1.0) * delta
		y += vy * delta
		if y <= 0.0:
			y = 0.0
			vy = 0.0
	ducking = duck and y <= 0.0
	for o in obstacles:
		o.x -= dx
	obstacles = obstacles.filter(func(o): return o.x + o.w > -8.0)
	_next -= dx
	if _next <= 0.0:
		_spawn(v)
		_next = rng.randf_range(gap.x, gap.y) * v
	var hit := _hit()
	if hit.is_empty():
		return false
	hit.ghost = true
	flash = FLASH
	if lives > 0:
		lives -= 1
	else:
		dead = true
	return true


## Boîte de collision du dino : x, bas, largeur, haut.
func body() -> Rect2:
	var s := DUCK if ducking else STAND
	return Rect2(DINO_X + INSET, y, s.x - 2.0 * INSET, s.y - INSET)


## Obstacle que touche le dino, vide si aucun.
func _hit() -> Dictionary:
	var d := body()
	for o in obstacles:
		if o.ghost:
			continue
		var bottom: float = o.y + (INSET if o.bird else 0.0)
		var box := Rect2(o.x + INSET, bottom, o.w - 2.0 * INSET, o.y + o.h - INSET - bottom)
		if d.intersects(box):
			return o
	return {}


## Obstacle au bord droit : un oiseau (après FIRST_BIRD), ou des blocs de minerai (un, deux côte à côte, deux
## empilés), seulement s'ils se sautent à cette vitesse.
func _spawn(v: float) -> void:
	var o := {"x": width + 4.0, "seed": rng.randi() % 1000, "ghost": false}
	if time > FIRST_BIRD and rng.randf() < birds:
		var roll := rng.randf()
		var k := 0
		while k < BIRD_ODDS.size() - 1 and roll >= BIRD_ODDS[k]:
			roll -= BIRD_ODDS[k]
			k += 1
		o.merge({"bird": true, "y": BIRD_Y[k], "w": BIRD.x, "h": BIRD.y})
	else:
		var cols := 1
		var rows := 1
		var roll := rng.randf()
		if roll < 0.25 and clears(2.0 * BLOCK, BLOCK, v):
			cols = 2
		elif roll < 0.4 and clears(BLOCK, 2.0 * BLOCK, v):
			rows = 2
		o.merge({"bird": false, "y": 0.0, "w": cols * BLOCK, "h": rows * BLOCK, "cols": cols, "rows": rows})
	obstacles.append(o)


## Un saut franchit-il, à la vitesse v, un obstacle de w × h posé au sol, avec au moins SLACK de marge ?
static func clears(w: float, h: float, v: float) -> bool:
	var apex := JUMP * JUMP / (2.0 * GRAVITY)
	var high := h - INSET
	if high >= apex:
		return false
	var above := 2.0 * sqrt(2.0 * (apex - high) / GRAVITY)  # temps passé plus haut que l'obstacle (s)
	var need := (w - 2.0 * INSET) + (STAND.x - 2.0 * INSET)  # distance à couvrir là-haut (u)
	return above - need / v >= SLACK
