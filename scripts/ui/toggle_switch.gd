class_name ToggleSwitch
extends Button
## Interrupteur en pixels (menu, terminal), sans texte : sa couleur dit l'état. Rail de W × H pixels (unit : taille d'un
## pixel), bouton carré dedans ; activé, rail à la couleur du jeu (UiKit.ACCENT, celle du logo) et bouton clair à
## droite ; désactivé, rail sombre et bouton pâle à gauche ; un peu plus clair au survol. Un clic appelle fn (qui change
## le réglage ; la page se refait).

const W := 11
const H := 6
const KNOB := 4

var on := false
var unit := 2.0  ## taille d'un pixel (1,5 : menu Multijoueur, deux fois plus petit que les Paramètres)


static func make(parent: Control, state: bool, fn: Callable, px := 2.0) -> ToggleSwitch:
	var t := ToggleSwitch.new()
	t.on = state
	t.unit = px
	t.flat = true
	t.focus_mode = Control.FOCUS_NONE
	t.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	t.custom_minimum_size = Vector2(W, H) * px
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.size_flags_horizontal = Control.SIZE_SHRINK_END
	if fn.is_valid():
		t.pressed.connect(fn)
	t.mouse_entered.connect(t.queue_redraw)
	t.mouse_exited.connect(t.queue_redraw)
	if parent:
		parent.add_child(t)
	return t


func _draw() -> void:
	var u := unit
	var at := ((size - Vector2(W, H) * u) / 2.0).floor()
	var hot := is_hovered()
	var rail := UiKit.ACCENT if on else Color(1, 1, 1, 0.16)
	if hot:
		rail = rail.lightened(0.15) if on else Color(1, 1, 1, 0.26)
	draw_rect(Rect2(at + Vector2(u, 0), Vector2(W - 2, H) * u), rail)  # coins coupés d'un pixel : rail arrondi en pixels
	draw_rect(Rect2(at + Vector2(0, u), Vector2(W, H - 2) * u), rail)
	var x := W - 1 - KNOB if on else 1
	draw_rect(Rect2(at + Vector2(x, 1) * u, Vector2.ONE * KNOB * u), Color(1, 1, 1) if on else Color(1, 1, 1, 0.5))
