class_name BoardRush
extends Control
## Fond qui file de l'alerte du grand écran (BoardAlert) entre deux épreuves de la frénésie d'un boss : le même décor que
## l'écran de sommeil (DreamBackdrop : blocs, pépites de tous les minerais, silhouettes de boss aux yeux rouges), mais
## lancé du centre vers les bords, de plus en plus vite, avec des traînées et des traits de vitesse ; très transparent,
## pour ne pas gêner la lecture du texte.

const COUNT := 64
const LINES := 44
const ORES := ["stone", "copper", "iron", "cobalt", "thorium", "gold"]
const TAIL := 0.42  # traînée, en part de la distance au centre
const BOSS_COUNT := 3

var _things: Array[Dictionary] = []  # kind (0 bloc, 1 pépite, 2 boss, 3 trait), angle, r (0 centre, 1 bord), taille, vitesse, couleur
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in COUNT + LINES:
		var th := {}
		_spawn(th, i)
		th.r = randf()  # déjà répartis dans la profondeur
		_things.append(th)
	visible = false
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))


func _ready() -> void:
	set_process(is_visible_in_tree())


func _spawn(th: Dictionary, i: int) -> void:
	var kind := 3 if i >= COUNT else (2 if i < BOSS_COUNT else (0 if i % 2 == 0 else 1))
	th.kind = kind
	th.angle = randf() * TAU
	th.r = randf_range(0.02, 0.12)
	th.size = randf_range(0.5, 1.0) * (3.2 if kind == 2 else 1.0)
	th.speed = randf_range(0.8, 1.4)
	th.color = Economy.color(ORES[randi() % ORES.size()]) if kind == 1 else (Color(1.0, 0.45, 0.35) if kind == 3 else Color(0.62, 0.64, 0.7))


func _process(delta: float) -> void:
	_t += delta
	for i in _things.size():
		var th: Dictionary = _things[i]
		th.r += th.speed * delta * (0.25 + th.r * 2.2)  # file de plus en plus vite en approchant
		if th.r > 1.25:
			_spawn(th, i)
	queue_redraw()


func _draw() -> void:
	var s := size
	var c := s / 2.0
	var reach := c.length()
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
		PackedColorArray([Color(0.07, 0.01, 0.01), Color(0.05, 0.01, 0.01), Color(0.08, 0.01, 0.01), Color(0.06, 0.01, 0.01)]))
	for th in _things:
		var dir := Vector2.from_angle(th.angle)
		var dist: float = th.r * reach
		var p := c + dir * dist
		var fade := minf(th.r * 4.0, 1.0)
		var tail: float = dist * TAIL * (2.0 if th.kind == 3 else 1.0)
		var base: float = s.y * (0.012 if th.kind == 3 else 0.05) * th.size * (0.3 + th.r * 1.6)
		var col: Color = th.color
		draw_set_transform(p, th.angle)
		var streak := col
		streak.a = fade * (0.12 if th.kind == 3 else 0.2)
		var none := col
		none.a = 0.0
		draw_polygon(PackedVector2Array([Vector2(-tail, -base / 2), Vector2(0, -base / 2), Vector2(0, base / 2), Vector2(-tail, base / 2)]),
			PackedColorArray([none, streak, streak, none]))
		if th.kind == 3:
			continue
		var h: float = base / 2.0
		col.a = fade * 0.35
		if th.kind == 1:
			draw_colored_polygon(PackedVector2Array([Vector2(h * 1.4, 0), Vector2(0, h * 1.4), Vector2(-h * 1.4, 0), Vector2(0, -h * 1.4)]), col)
		else:
			draw_rect(Rect2(-h, -h, base, base), col)
		if th.kind == 2:  # le boss : deux yeux rouges et une bouche
			var eye := Color(1.0, 0.12, 0.1, fade * (0.4 + 0.1 * sin(_t * 9.0 + th.angle)))
			draw_rect(Rect2(-h * 0.55, -h * 0.5, h * 0.35, h * 0.3), eye)
			draw_rect(Rect2(h * 0.2, -h * 0.5, h * 0.35, h * 0.3), eye)
			draw_rect(Rect2(-h * 0.5, h * 0.3, h, h * 0.15), eye)
	draw_set_transform(Vector2.ZERO, 0.0)
