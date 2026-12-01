class_name ScreenWallpaper
extends Control
## Fond d'écran du terminal selon le skin de la salle (Terminal.recolor), sous la page et très discret (ALPHA) :
## Nouvel An, des gerbes de feu d'artifice semées sur l'écran ; les autres skins, rien.

const ALPHA := 0.2
const COLORS := [Color(1, 0.82, 0.35), Color(0.6, 0.8, 1), Color(1, 1, 1)]

var skin := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = ALPHA


func use(s: String) -> void:
	skin = s
	visible = s == "newyear"
	queue_redraw()


func _draw() -> void:
	if skin != "newyear":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	for i in 9:  # une gerbe par case d'une grille 3 × 3, décalée au hasard : bien réparties
		var at := (Vector2(i % 3, floori(i / 3.0)) + Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8))) * size / 3.0
		_burst(at, rng.randf_range(14, 26), COLORS[i % COLORS.size()], rng.randi_range(8, 12))


## Gerbe : rayons autour de at, une étincelle au bout de chacun.
func _burst(at: Vector2, r: float, c: Color, rays: int) -> void:
	for k in rays:
		var d := Vector2.from_angle(TAU * k / rays)
		draw_line(at + d * r * 0.35, at + d * r * 0.85, c, 1.5, true)
		draw_circle(at + d * r, 1.6, c, true, -1.0, true)
	draw_circle(at, 2.0, c, true, -1.0, true)
