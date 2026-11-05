class_name TickBox
extends Control
## Case blanche d'un objectif (tutoriel, sur le grand écran) : la coche s'y trace trait par trait quand done passe de
## 0 à 1, et déborde un peu de la case, comme à la main.

const GREEN := Color(0.35, 1.0, 0.45)

var done := 0.0:
	set(v):
		done = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(func(): pivot_offset = size / 2)  # le bond part du centre


func _draw() -> void:
	var line := maxf(size.x * 0.08, 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.15))
	draw_rect(Rect2(Vector2.ONE * line / 2, size - Vector2.ONE * line), Color.WHITE, false, line)
	if done <= 0.0:
		return
	var a := Vector2(0.18, 0.5) * size
	var b := Vector2(0.42, 0.78) * size
	var c := Vector2(0.98, 0.0) * size
	draw_line(a, a.lerp(b, clampf(done / 0.35, 0.0, 1.0)), GREEN, line * 1.6, true)
	if done > 0.35:
		draw_line(b, b.lerp(c, (done - 0.35) / 0.65), GREEN, line * 1.6, true)
