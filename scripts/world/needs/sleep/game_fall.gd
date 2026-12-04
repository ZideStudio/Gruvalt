class_name GameFall
extends SleepGame
## Pépites qui tombent : cliquer dessus avant le sol. Une pépite au sol ou un bloc de pierre cliqué coûte une vie, trois
## vies ; les dorées valent trois, des pépites tombent plus vite à chaque seconde. Perdre les trois vies réveille.

const ORES := ["copper", "iron", "cobalt", "thorium", "gold"]
const LIVES := 3
const FLOOR_Y := STAGE.y - 8.0

var lives := LIVES
var _gap := 0.0
var _items: Array[Dictionary] = []  # pos, speed, r, ore ("stone" : bloc à ne pas toucher)
var _flash := 0.0


func _process(delta: float) -> void:
	if tick(delta):
		return
	var k := _t / time
	_flash = maxf(_flash - delta, 0.0)
	_gap -= delta
	if _gap <= 0.0:
		_gap = lerpf(0.5, 0.15, k) * randf_range(0.7, 1.2)
		var ore: String = "stone" if randf() < 0.22 else (ORES[randi() % ORES.size()] if randf() > 0.12 else "gold")
		_items.append({"pos": Vector2(randf_range(16, STAGE.x - 16), -12.0), "speed": randf_range(90, 140) * (1.0 + 1.3 * k),
			"r": randf_range(9, 13), "ore": ore})
	for it in _items:
		it.pos.y += it.speed * delta
	for i in range(_items.size() - 1, -1, -1):
		if _items[i].pos.y >= FLOOR_Y:
			if _items[i].ore != "stone":
				_hurt()
			_items.remove_at(i)
	queue_redraw()


func _hurt() -> void:
	lives -= 1
	_flash = 0.25
	if lives <= 0:
		lose()


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or _over:
		return
	for i in range(_items.size() - 1, -1, -1):
		if _items[i].pos.distance_to(e.position) <= _items[i].r + 4.0:
			if _items[i].ore == "stone":
				_hurt()
			else:
				score += 3 if _items[i].ore == "gold" else 1
			_items.remove_at(i)
			break
	accept_event()


func _draw() -> void:
	draw_rect(Rect2(0, FLOOR_Y, STAGE.x, 8), Color(0.5, 0.15, 0.12, 0.35))
	for it in _items:
		if it.ore == "stone":
			var h: float = it.r
			draw_rect(Rect2(it.pos.x - h, it.pos.y - h, h * 2, h * 2), Color(0.38, 0.38, 0.4))
			draw_rect(Rect2(it.pos.x - h, it.pos.y - h, h * 2, 4), Color(0.5, 0.5, 0.52))
		else:
			nugget(it.pos, it.r, Economy.color(it.ore))
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, STAGE), Color(1, 0.1, 0.1, _flash))
	text(Vector2(10, 22), str(score), 18)
	for i in lives:
		nugget(Vector2(STAGE.x - 16 - i * 16, 16), 5.0, Color(1, 0.4, 0.4))
	clock()
