class_name SleepGame
extends Control
## Mini-jeu du lit (SleepScreen) : une scène de STAGE px, la souris de la scène est la pioche du jeu (MenuCursor).
## Sous-classes : GameFall (pépites qui tombent), GamePong (pong contre un bot). Chronométré à `needs.sleep_game_time` s, dur : tenir jusqu'au bout est gagner ; perdre (`lose()`) réveille tout
## de suite. `done(score, won)` rend le score.

signal done(score: int, won: bool)

const STAGE := Vector2(480, 270)
const IDS := ["fall", "pong"]  # clés des records (GameState.records) et des textes SLEEP_<ID>

var score := 0
var time := float(Economy.data.needs.sleep_game_time)
var _t := 0.0  # temps écoulé (s)
var _over := false


func _init() -> void:
	custom_minimum_size = STAGE
	size = STAGE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


static func make(id: String) -> SleepGame:
	if id == "pong":
		return GamePong.new()
	return GameFall.new()


## Avance le chrono (à appeler à chaque image) ; vrai quand le temps est écoulé (la partie est alors gagnée).
func tick(delta: float) -> bool:
	if _over:
		return true
	_t += delta
	if _t >= time:
		finish(true)
		return true
	return false


func lose() -> void:
	finish(false)


func finish(won := true) -> void:
	if _over:
		return
	_over = true
	done.emit(score, won)


## Chrono en haut : la barre se vide, les secondes restantes au centre.
func clock() -> void:
	var k := clampf(1.0 - _t / time, 0.0, 1.0)
	draw_rect(Rect2(0, 0, STAGE.x, 4), Color(1, 1, 1, 0.08))
	draw_rect(Rect2(0, 0, STAGE.x * k, 4), Color(1, 0.55, 0.35) if k < 0.25 else Color(0.8, 0.85, 1.0, 0.7))
	text(Vector2(STAGE.x / 2, 22), "%d" % ceili(maxf(time - _t, 0.0)), 16, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, 0)


func text(at: Vector2, s: String, px := 14, c := Color(1, 1, 1, 0.85), align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(get_theme_default_font(), at, s, align, width, UiKit.size(px), c)


## Pépite du décor et des jeux : un losange de la couleur de son minerai, avec un reflet.
func nugget(at: Vector2, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), c)
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, 0)]), c.lightened(0.35))
