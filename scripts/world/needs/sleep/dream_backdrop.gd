class_name DreamBackdrop
extends Control
## Fond de l'écran de sommeil (SleepScreen), à la place du noir : un dégradé nocturne où dérivent, très discrets, des
## blocs, des pépites de tous les minerais et deux silhouettes de boss aux yeux rouges. plain (règles d'une épreuve au
## grand écran, BoardRules) : des blocs seuls, en lévitation, sur un fond noir et gris.

const COUNT := 30
const PLAIN_FPS := 20.0  # plain : si lent que redessiner plus souvent ne se verrait pas
const NIGHT := [Color(0.004, 0.005, 0.012), Color(0.006, 0.008, 0.016), Color(0.016, 0.012, 0.024), Color(0.012, 0.01, 0.02)]
const GREY := [Color(0.012, 0.012, 0.014), Color(0.016, 0.016, 0.018), Color(0.07, 0.07, 0.075), Color(0.055, 0.055, 0.06)]
const ORES := ["stone", "copper", "iron", "cobalt", "thorium", "gold"]

var _things: Array[Dictionary] = []  # kind (0 bloc, 1 pépite, 2 boss), pos, size, drift, phase, color
var _t := 0.0
var _wait := 0.0
var _plain := false


func _init(plain := false) -> void:
	_plain = plain
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in COUNT:
		var kind := 0 if plain else 2 if i < 2 else (0 if i % 2 == 0 else 1)
		var size := 150.0 if kind == 2 else randf_range(14.0, 46.0)
		_things.append({"kind": kind, "pos": Vector2(randf(), randf()), "size": size, "drift": randf_range(0.004, 0.012) * (0.4 if kind == 2 else 2.5 if plain else 1.0),
			"phase": randf() * TAU, "color": Economy.color(ORES[randi() % ORES.size()]) if kind == 1 else Color(0.5, 0.52, 0.58)})


func _process(delta: float) -> void:
	_t += delta
	for th in _things:
		th.pos.y -= th.drift * delta
		if th.pos.y < -0.2:
			th.pos.y = 1.2
	_wait -= delta
	if not _plain or _wait <= 0.0:
		_wait = 1.0 / PLAIN_FPS
		queue_redraw()


func _draw() -> void:
	var s := size
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
		PackedColorArray(GREY if _plain else NIGHT))
	for th in _things:
		var p := Vector2(th.pos.x * s.x + sin(_t * 0.4 + th.phase) * 14.0, th.pos.y * s.y)
		draw_set_transform(p, sin(_t * 0.2 + th.phase) * 0.4)
		var c: Color = th.color
		c.a = 0.04 if th.kind == 2 else 0.06
		var h: float = th.size / 2.0
		if th.kind == 1:
			draw_colored_polygon(PackedVector2Array([Vector2(0, -h), Vector2(h, 0), Vector2(0, h), Vector2(-h, 0)]), c)
		else:
			draw_rect(Rect2(-h, -h, th.size, th.size), c)
			if th.kind == 2:  # le boss : deux yeux et une bouche qui luisent à peine
				var eye := Color(0.9, 0.12, 0.1, 0.07 + 0.025 * sin(_t * 1.3 + th.phase))
				draw_rect(Rect2(-h * 0.55, -h * 0.35, h * 0.35, h * 0.28), eye)
				draw_rect(Rect2(h * 0.2, -h * 0.35, h * 0.35, h * 0.28), eye)
				draw_rect(Rect2(-h * 0.5, h * 0.3, h, h * 0.15), eye)
	draw_set_transform(Vector2.ZERO, 0.0)
