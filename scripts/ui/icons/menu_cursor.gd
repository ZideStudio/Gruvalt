class_name MenuCursor
extends Control
## Curseur du menu : une petite pioche à la place de la souris, sa pointe sur le point cliqué. Au clic elle se lève
## puis frappe ; onde d'impact et éclats à la pointe. Posé au-dessus du menu, sans fondu. Même dessin que l'icône
## de la pioche (`Icon`, via `draw_pickaxe`).

const TILT := -0.7  # inclinaison du manche (rad) : bas à droite, haut à gauche
const SIZE := 1.3  # échelle du dessin
const TIP := Vector2(-12.5, 7)  # pointe du bec, dans le dessin manche droit
## Pièces du dessin, manche droit, centre du fer en (0, 0), y vers le bas ; reprises en 3D par Pickaxe.
const HANDLE := Rect2(-1.5, 0, 3, 23)  # manche
const HILT := Rect2(-1.8, 16, 3.6, 7)  # poignée
const EYE := Rect2(-2.5, -3.5, 5, 7)  # œil (collier), autour du haut du manche
## Fer : du talon par le dessus jusqu'à la pointe (TIP), puis le dessous en revenant. Dessus et dessous ont autant de
## points : Pickaxe les prend deux à deux pour trancher le fer.
const HEAD := [Vector2(4, -2.5), Vector2(-5, -2.5), Vector2(-8.5, -1), Vector2(-11, 2), TIP, Vector2(-10, 3.5),
	Vector2(-7, 1.8), Vector2(-4, 2), Vector2(4, 2)]
const HILT_SHADE := 0.35  # poignée plus sombre que le manche
const EYE_SHADE := 0.3  # œil plus sombre que le fer
const GRIP := Vector2(0, 21)  # la main, pivot du geste
const CENTER := Vector2(-0.89, 8.08)  # milieu du dessin une fois penché (icône)
const RAISE := 0.5  # tête levée avant la frappe (rad)
const WOOD := Color(0.35, 0.24, 0.13)
const SHARD_LIFE := 0.45

var world: MineFloor
var size_k := 1.0  # échelle en plus de SIZE (plus petite devant un écran : Terminal)
var _angle := 0.0
var _rings: Array[Vector3] = []  # x, y : point d'impact ; z : âge en secondes
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func show_cursor(on: bool) -> void:
	visible = on
	set_process(on)
	_angle = 0.0
	_rings.clear()


func _input(e: InputEvent) -> void:
	if visible and e is InputEventMouseButton and e.pressed and e.button_index < MOUSE_BUTTON_WHEEL_UP:
		strike()


## Coup : la tête se lève autour de la main puis retombe, pointe sur le point cliqué ; son, onde et éclats à l'impact.
func strike() -> void:
	if _tween:
		_tween.kill()
	var p := get_viewport().get_mouse_position()
	_tween = create_tween()
	_tween.tween_property(self, "_angle", RAISE, 0.05).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_angle", 0.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func():
		if world:
			world.sfx.ui("hover", Sfx.HOVER_DB)
		_rings.append(Vector3(p.x, p.y, 0.0))
		burst(p, Color(0.85, 0.82, 0.76), 7, 26.0))


## Éclats carrés projetés puis retombant, en fondu.
func burst(at: Vector2, color: Color, count: int, speed: float) -> void:
	for i in count:
		var s := ColorRect.new()
		s.color = color.darkened(randf() * 0.35)
		s.size = Vector2.ONE * randf_range(2.0, 4.0)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.position = at
		add_child(s)
		var v := Vector2.from_angle(randf_range(-PI, 0.0)) * speed * randf_range(0.5, 1.4)
		var t := s.create_tween().set_parallel()
		t.tween_property(s, "position:x", at.x + v.x, SHARD_LIFE)
		t.tween_property(s, "position:y", at.y + v.y + 30.0, SHARD_LIFE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(s, "modulate:a", 0.0, SHARD_LIFE)
		t.chain().tween_callback(s.queue_free)


func _process(delta: float) -> void:
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i].z += delta
		if _rings[i].z > 0.25:
			_rings.remove_at(i)
	queue_redraw()


func _draw() -> void:
	for r in _rings:
		var k := r.z / 0.25
		draw_arc(Vector2(r.x, r.y), 4.0 + 18.0 * k, 0.0, TAU, 20, Color(1, 1, 1, 1.0 - k), 2.0)
	# Pointe à la souris ; le geste pivote autour de la main.
	var xf := Transform2D(TILT, Vector2.ONE * SIZE * size_k, 0.0, get_viewport().get_mouse_position())
	xf *= Transform2D(0.0, GRIP - TIP) * Transform2D(_angle, Vector2.ZERO) * Transform2D(0.0, TIP - GRIP)
	xf *= Transform2D(0.0, -TIP)
	draw_pickaxe(self, xf, Color.html(Economy.pickaxe(GameState.pickaxe).color), SkinPalettes.tool("pickaxe"))


## Pioche dessinée manche droit (centre de la tête en 0,0, manche vers le bas), placée par xf : dessus de la tête
## plat et perpendiculaire au manche, bec recourbé à gauche, simple talon à droite ; pièces cernées de noir.
## skin : couleurs du skin (SkinPalettes.tool) : manche, poignée, œil, anneaux ; la tête garde celle du palier forgé.
static func draw_pickaxe(ci: CanvasItem, xf: Transform2D, head: Color, skin := {}) -> void:
	ci.draw_set_transform_matrix(xf)
	_box(ci, HANDLE, skin.get("handle", WOOD))
	if skin.has("ring"):
		for y in [6.0, 11.0]:
			_box(ci, Rect2(HANDLE.position.x - 0.3, y, HANDLE.size.x + 0.6, 1.4), skin.ring)
	_box(ci, HILT, skin.get("hilt", WOOD.darkened(HILT_SHADE)))
	_part(ci, HEAD, head)
	_box(ci, EYE, skin.get("eye", head.darkened(EYE_SHADE)))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _part(ci: CanvasItem, points: Array, c: Color) -> void:
	var p := PackedVector2Array(points)
	ci.draw_colored_polygon(p, c)
	p.append(p[0])
	ci.draw_polyline(p, Color.BLACK, 1.0, true)


static func _box(ci: CanvasItem, r: Rect2, c: Color) -> void:
	_part(ci, [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], c)
