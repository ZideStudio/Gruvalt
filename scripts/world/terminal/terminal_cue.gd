class_name TerminalCue
extends Control
## Repère dans l'écran du terminal, comme celui du HUD (InfoMarker) qui s'y cache : un cadre qui pulse autour de ce
## qu'il faut cliquer, et un triangle qui le pointe en sautillant. wanted : les clés visées, la première présente sur
## la page l'emporte (tutoriel : l'achat des gants, sinon leur onglet, sinon la case Améliorations, sinon le retour).
## Les pages marquent leurs boutons (mark) à chaque reconstruction.

const SIZE := 6.0  # demi-longueur du triangle (px de l'écran)
const GAP := 4.0  # entre le triangle et sa cible
const BOUNCE := 2.5

var wanted: Array = []
var _spots := {}  # clé → Control de la page en cours
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func mark(key: String, c: Control) -> void:
	_spots[key] = c


func _target() -> Control:
	for key in wanted:
		var c = _spots.get(key)  # sans type : la page reconstruite a pu libérer le Control repéré
		if not is_instance_valid(c):
			_spots.erase(key)
		elif not c.is_queued_for_deletion() and c.is_visible_in_tree():
			return c
	return null


func _process(delta: float) -> void:
	_t += delta
	visible = not wanted.is_empty()
	if visible:
		queue_redraw()


func _draw() -> void:
	var c := _target()
	if c == null:
		return
	var r := c.get_global_rect().grow(2.0)
	var pulse := 0.5 + 0.5 * sin(_t * 4.5)
	var color := InfoMarker.COLOR
	draw_rect(r, Color(color, 0.45 + 0.45 * pulse), false, 2.0)
	var below := r.position.y < SIZE * 2 + GAP + BOUNCE + 4  # trop haut : pointé par en dessous
	var hop := absf(sin(_t * 3.0)) * BOUNCE
	var tip := Vector2(r.get_center().x, r.end.y + GAP + hop if below else r.position.y - GAP - hop)
	var d := -1.0 if below else 1.0  # sens de la pointe : vers le bas (1) ou vers le haut (-1)
	for s in [SIZE + 1.5, SIZE]:
		var col := Color(0, 0, 0, 0.6) if s > SIZE else Color(color, 0.85 + 0.15 * pulse)
		var p := tip + Vector2(0, -d * (s - SIZE))
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(-s * 0.8, -d * s * 1.6), p + Vector2(s * 0.8, -d * s * 1.6)]), col)
