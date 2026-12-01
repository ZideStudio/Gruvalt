class_name ThrowCharge
extends Control
## Charge du lancer d'outil (ToolThrow) : un fin cercle tout contre le réticule, qui part du haut et en fait le tour
## dans le sens horaire à mesure que la touche est tenue ; plein, il scintille. Redessiné seulement quand la charge
## change (rien entre deux lancers). Caché avec le HUD.

const RADIUS := 7.0
const WIDTH := 1.5

## 0 à 1 ; négatif : caché.
var amount := -1.0:
	set(v):
		if v == amount and v < 1.0:  # plein : redessiné à chaque image pour scintiller
			return
		amount = v
		visible = v > 0.0 and Settings.get_value("hud")
		if visible:
			queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func _draw() -> void:
	var full := amount >= 1.0
	var a := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.018) if full else 0.85
	draw_arc(size / 2, RADIUS, -PI / 2, -PI / 2 + TAU * amount, 40, Color(UiKit.ACCENT if full else UiKit.TEXT, a), WIDTH, true)
