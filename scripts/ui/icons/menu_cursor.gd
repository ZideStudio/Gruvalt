class_name MenuCursor
extends Control
## Curseur du menu : la pioche du palier forgé (et son skin) à la place de la souris, en sprite pixel (CursorSprite),
## sa pointe sur le point cliqué, une ombre portée dessous. Tout bouge sur des ressorts : le fer traîne derrière la
## souris comme un pendule, se lève un peu au survol d'un bouton (prêt à frapper) ; au clic, élan en arrière en
## s'étirant, frappe qui dépasse, écrasement à l'impact (onde, étoile, éclats, son) puis tremblement élastique.
## Éclats : petites particules à gravité (CursorBits). Même dessin que l'icône de la pioche (`Icon`, `draw_pickaxe`).

const TILT := -0.7  # inclinaison du manche (rad) : bas à droite, haut à gauche
const SIZE := 1.3  # échelle du dessin
const TIP := Vector2(-12.5, 7)  # pointe du bec, dans le dessin manche droit
## Pièces du dessin, manche droit, centre du fer en (0, 0), y vers le bas ; reprises en 3D par Pickaxe.
const HANDLE := Rect2(-1.5, 0, 3, 23)  # manche
const HILT := Rect2(-1.8, 16, 3.6, 7)  # poignée
const EYE := Rect2(-2.5, -3.5, 5, 7)  # œil (collier), autour du haut du manche
## Fer : du talon par le dessus jusqu'à la pointe (TIP), puis le dessous en revenant. Dessus et dessous ont autant de
## points : Pickaxe les prend deux à deux pour trancher le fer. Talon en tête de marteau (collet resserré, face
## carrée évasée) : le contrepoids du bec, sans lui le fer paraît cassé.
const HEAD := [Vector2(6.5, -3.1), Vector2(5, -3.1), Vector2(3.4, -2.3), Vector2(-5, -2.5), Vector2(-8.5, -1),
	Vector2(-11, 2), TIP, Vector2(-10, 3.5), Vector2(-7, 1.8), Vector2(-4, 2), Vector2(3.4, 1.8), Vector2(5, 2.7),
	Vector2(6.5, 2.7)]
const HILT_SHADE := 0.35  # poignée plus sombre que le manche
const EYE_SHADE := 0.3  # œil plus sombre que le fer
const GRIP := Vector2(0, 21)  # la main, pivot du geste
const CENTER := Vector2(-0.22, 7.29)  # milieu du dessin une fois penché (icône)
const WOOD := Color(0.35, 0.24, 0.13)
## Geste (rad, ressorts : raideur, amortissement).
const RAISE := 0.75  # tête levée pendant l'élan
const OVERSHOOT := -0.32  # la frappe dépasse le repos
const READY := 0.16  # tête un peu levée au survol d'un bouton
const SWAY := 0.0011  # traîne du fer par px/s de souris
const SWAY_MAX := 0.4
const WINDUP := 0.05  # s d'élan
const WOBBLE := 0.3  # s après l'impact avant le repos
const REBOUND := 0.1  # part de la vitesse de frappe rendue vers le haut à l'impact
## Ressorts (raideur, amortissement) : après l'impact, presque critiques, pour revenir vite sans rebondir.
const SPRING := {"idle": Vector2(260, 16), "windup": Vector2(1500, 50), "swing": Vector2(3600, 20), "wobble": Vector2(900, 48)}
const SCALE_SPRING := Vector2(900, 44)
const SQUASH := Vector2(1.18, 0.85)  # écrasement à l'impact
const STRETCH := Vector2(0.9, 1.12)  # étirement pendant l'élan
const SHADOW := Color(0, 0, 0, 0.35)
const RING_LIFE := 0.25

static var shown := 0  ## pioches affichées, celle de GameCursor à part : elle se tait tant qu'il y en a une

var world: MineFloor
var fallback := false  ## celle de GameCursor : pas comptée dans shown
var _counted := false
var size_k := 1.0  # échelle en plus de SIZE (plus petite devant un écran : Terminal)
var bits := CursorBits.new()
var _tex: ImageTexture
var _origin := Vector2.ZERO  # pointe du bec dans la texture
var _key := ""  # couleur, skin et taille du sprite en cours
var _angle := 0.0
var _spin := 0.0  # vitesse angulaire
var _scale := Vector2.ONE
var _scale_v := Vector2.ZERO
var _phase := "idle"
var _phase_t := 0.0
var _hit_at := Vector2.ZERO
var _mouse := Vector2.ZERO
var _vel := Vector2.ZERO  # vitesse lissée de la souris (px/s)
var _time := 0.0
var _rings: Array[Vector3] = []  # x, y : point d'impact ; z : âge en secondes
var _check := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func show_cursor(on: bool) -> void:
	visible = on
	_track(on and is_inside_tree())
	set_process(on)
	_angle = 0.0
	_spin = 0.0
	_scale = Vector2.ONE
	_scale_v = Vector2.ZERO
	_phase = "idle"
	_rings.clear()
	bits.clear()
	_mouse = get_viewport().get_mouse_position() if is_inside_tree() else Vector2.ZERO
	_refresh()


func _enter_tree() -> void:
	if is_node_ready():
		_track(visible)


func _exit_tree() -> void:
	_track(false)


func _track(on: bool) -> void:
	on = on and not fallback
	if on != _counted:
		_counted = on
		shown += 1 if on else -1


func _input(e: InputEvent) -> void:
	if visible and e is InputEventMouseButton and e.pressed and e.button_index < MOUSE_BUTTON_WHEEL_UP:
		strike()


## Coup : élan, frappe, impact au point cliqué (le geste suit la souris si elle bouge).
func strike() -> void:
	_phase = "windup"
	_phase_t = 0.0
	_hit_at = get_viewport().get_mouse_position()


## Éclats carrés projetés depuis at, qui retombent en tournant et s'effacent.
func burst(at: Vector2, color: Color, count: int, speed: float) -> void:
	bits.burst(at, color, count, speed)


## Texte cassé : éclats sur toute sa surface, projetés vers le haut, et poussière qui traîne (BreakItem).
func shatter(r: Rect2, color: Color, count: int) -> void:
	bits.shatter(r, color, count)


func _process(delta: float) -> void:
	var dt := minf(delta, 1.0 / 20.0)
	_time += dt
	var m := get_viewport().get_mouse_position()
	_vel = _vel.lerp((m - _mouse) / maxf(dt, 0.001), minf(1.0, dt * 12.0))
	_mouse = m
	_step_phase(dt)
	var steps := ceili(dt / (1.0 / 240.0))
	for i in steps:
		_springs(dt / steps)
	bits.update(dt)
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i].z += dt
		if _rings[i].z > RING_LIFE:
			_rings.remove_at(i)
	_check += 1
	if _check % 30 == 0:
		_refresh()
	queue_redraw()


func _step_phase(dt: float) -> void:
	_phase_t += dt
	match _phase:
		"windup":
			if _phase_t >= WINDUP:
				_phase = "swing"
				_phase_t = 0.0
		"swing":
			if _angle <= 0.0 or _phase_t > 0.16:
				_impact()
		"wobble":
			if _phase_t > WOBBLE:
				_phase = "idle"


func _impact() -> void:
	_phase = "wobble"
	_phase_t = 0.0
	_spin = absf(_spin) * REBOUND  # petit rebond : la tête repart à peine vers le haut
	_scale = SQUASH
	_scale_v = Vector2.ZERO
	var p := _mouse
	if world:
		world.sfx.ui("hover", Sfx.HOVER_DB)
	_rings.append(Vector3(p.x, p.y, 0.0))
	bits.burst(p, Color(0.85, 0.82, 0.76), 9, 70.0)
	bits.star(p)


## Ressorts de l'angle et de l'échelle, vers la cible de la phase en cours.
func _springs(dt: float) -> void:
	var target := 0.0
	match _phase:
		"windup":
			target = RAISE
		"swing":
			target = OVERSHOOT
		_:
			target = clampf(-_vel.x * SWAY, -SWAY_MAX, SWAY_MAX) + sin(_time * 2.3) * 0.02
			if _phase == "idle" and _hovering():
				target += READY
	var s: Vector2 = SPRING[_phase]
	_spin += (s.x * (target - _angle) - s.y * _spin) * dt
	_angle += _spin * dt
	var want := STRETCH if _phase == "windup" else (Vector2.ONE * 1.08 if _phase == "idle" and _hovering() else Vector2.ONE)
	_scale_v += (SCALE_SPRING.x * (want - _scale) - SCALE_SPRING.y * _scale_v) * dt
	_scale += _scale_v * dt


## Souris sur un bouton actif du même écran (menu) : la pioche se tient prête.
func _hovering() -> bool:
	var c := get_viewport().gui_get_hovered_control()
	return c is BaseButton and not (c as BaseButton).disabled


## Sprite refait quand le palier forgé, le skin ou la taille changent.
func _refresh() -> void:
	var head := Color.html(Economy.pickaxe(GameState.pickaxe).color)
	var skin: Dictionary = SkinPalettes.tool("pickaxe")
	var key := "%s|%s|%s" % [head.to_html(), str(skin), size_k]
	if key == _key:
		return
	_key = key
	var built := CursorSprite.build(head, skin, SIZE * size_k)
	_tex = built[0]
	_origin = built[1]


func _draw() -> void:
	bits.draw(self)
	for r in _rings:
		var k := r.z / RING_LIFE
		draw_arc(Vector2(r.x, r.y), 4.0 + 20.0 * k, 0.0, TAU, 20, Color(1, 1, 1, 1.0 - k), 2.0)
	if not _tex:
		return
	# Pointe sur la souris ; le geste pivote autour de la main, l'écrasement autour de la pointe.
	var grip := Transform2D(TILT, Vector2.ONE * SIZE * size_k, 0.0, Vector2.ZERO) * (GRIP - TIP)
	var xf := Transform2D(0.0, _scale, 0.0, _mouse.round()) * Transform2D(0.0, grip) * Transform2D(_angle, Vector2.ZERO) \
		* Transform2D(0.0, -grip)
	draw_set_transform_matrix(Transform2D(0.0, Vector2(1, 2)) * xf)
	draw_texture(_tex, -_origin, SHADOW)
	draw_set_transform_matrix(xf)
	draw_texture(_tex, -_origin)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Pioche dessinée manche droit (centre de la tête en 0,0, manche vers le bas), placée par xf : dessus de la tête
## plat et perpendiculaire au manche, bec recourbé à gauche, talon en marteau à droite ; pièces cernées de noir.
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
