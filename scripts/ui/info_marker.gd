class_name InfoMarker
extends Control
## Repère de l'objectif du tutoriel (et, d'une autre couleur, Hud.cue : ce qu'une épreuve ou un boss désigne) : un
## petit triangle qui scintille à peine. Cible dans le champ : il se pose
## au-dessus d'elle et la pointe ; sinon il glisse au bord de l'écran, pointé vers elle. Caché avec le HUD.

const SIZE := 5.5  # demi-longueur du triangle (px)
const EDGE := 14.0  # retrait du bord de l'écran
const ABOVE := 9.0  # au-dessus de la cible
const COLOR := Color(1.0, 0.93, 0.74)
const FOLLOW := 14.0  # vitesse à laquelle il rejoint sa place

var player: Player
var color := COLOR
var target := Callable()  # renvoie la position globale visée (Vector3), ou null
var _pos := Vector2.ZERO
var _angle := 0.0
var _placed := false
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


## Nouvelle cible (Callable vide : plus de repère).
func point(fn: Callable) -> void:
	target = fn
	_placed = false


func _process(delta: float) -> void:
	var p: Variant = target.call() if target.is_valid() else null
	visible = p is Vector3 and Settings.get_value("hud") and is_instance_valid(player) and not player.hud.screen_view
	if not visible:
		_placed = false
		return
	_t += delta
	var cam := player.cam
	var screen := get_viewport_rect().size
	var local: Vector3 = cam.global_transform.affine_inverse() * (p as Vector3)
	var goal := Vector2.ZERO
	var angle := PI / 2  # vers le bas : posé au-dessus de la cible
	var inside := false
	if local.z < -0.2:
		var s := cam.unproject_position(p)
		inside = Rect2(Vector2(EDGE, EDGE + ABOVE), screen - Vector2(EDGE * 2, EDGE * 2 + ABOVE)).has_point(s)
		goal = s - Vector2(0, ABOVE + sin(_t * 3.0) * 1.2)
	if not inside:  # au bord, dans la direction de la cible (derrière : selon son côté)
		var d := Vector2(local.x, -local.y)
		d = d.normalized() if d.length() > 0.001 else Vector2.DOWN
		var half := screen / 2 - Vector2(EDGE, EDGE)
		goal = screen / 2 + d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
		angle = d.angle()
	if not _placed:
		_pos = goal
		_angle = angle
		_placed = true
	else:
		var f := 1.0 - exp(-FOLLOW * delta)
		_pos = _pos.lerp(goal, f)
		_angle = lerp_angle(_angle, angle, f)
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 4.5)
	draw_colored_polygon(_tri(SIZE + 3.0), Color(color, 0.1 + 0.1 * pulse))  # halo
	draw_colored_polygon(_tri(SIZE + 1.2), Color(0, 0, 0, 0.55))  # liseré : lisible sur tout fond
	draw_colored_polygon(_tri(SIZE), Color(color, 0.85 + 0.15 * pulse))


## Triangle pointé dans la direction _angle, centré sur _pos.
func _tri(s: float) -> PackedVector2Array:
	var d := Vector2.from_angle(_angle)
	var n := d.orthogonal()
	var c := _pos.round()
	return PackedVector2Array([c + d * s, c - d * s * 0.6 + n * s * 0.8, c - d * s * 0.6 - n * s * 0.8])
