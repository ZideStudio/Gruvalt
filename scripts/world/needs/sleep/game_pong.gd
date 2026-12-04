class_name GamePong
extends SleepGame
## Pong contre un bot, la balle est une pépite : un point chaque fois que le bot la manque, trois vies. Le bot devient
## plus vif et la balle plus rapide à chaque point ; une deuxième balle arrive en cours de partie. Trois balles
## ratées réveillent.

const PAD := Vector2(8, 40)
const LIVES := 3
const SECOND_BALL := 12.0  # à partir de là, deux balles en jeu (s)

var lives := LIVES
var _balls: Array[Dictionary] = []  # pos, vel, wait
var _me := STAGE.y / 2
var _bot := STAGE.y / 2


func _ready() -> void:
	_balls.append(_serve(1.0))


func _serve(dir: float) -> Dictionary:
	return {"pos": STAGE / 2, "vel": Vector2(dir * (200.0 + 10.0 * score), randf_range(-90, 90)), "wait": 0.7}


func _process(delta: float) -> void:
	if tick(delta):
		return
	_me = clampf(get_local_mouse_position().y, PAD.y / 2, STAGE.y - PAD.y / 2)
	if _t > SECOND_BALL and _balls.size() < 2:
		_balls.append(_serve(-1.0))
	# Le bot suit la balle qui arrive vers lui, vite et sans trembler.
	var target: Dictionary = _balls[0]
	for b in _balls:
		if b.vel.x > 0.0 and (target.vel.x <= 0.0 or b.pos.x > target.pos.x):
			target = b
	_bot = clampf(move_toward(_bot, target.pos.y, (150.0 + 15.0 * score) * delta), PAD.y / 2, STAGE.y - PAD.y / 2)
	for b in _balls:
		_step(b, delta)
	queue_redraw()


func _step(b: Dictionary, delta: float) -> void:
	if b.wait > 0.0:
		b.wait -= delta
		return
	b.pos += b.vel * delta
	if b.pos.y < 6.0 or b.pos.y > STAGE.y - 6.0:
		b.vel.y = -b.vel.y
		b.pos.y = clampf(b.pos.y, 6.0, STAGE.y - 6.0)
	if b.vel.x < 0.0 and b.pos.x < 22.0 and absf(b.pos.y - _me) < PAD.y / 2 + 6.0:  # ma raquette
		_bounce(b, _me, 1.0)
	elif b.vel.x > 0.0 and b.pos.x > STAGE.x - 22.0 and absf(b.pos.y - _bot) < PAD.y / 2 + 6.0:
		_bounce(b, _bot, -1.0)
	elif b.pos.x < -10.0:
		lives -= 1
		if lives <= 0:
			lose()
		else:
			b.merge(_serve(1.0), true)
	elif b.pos.x > STAGE.x + 10.0:
		score += 1
		b.merge(_serve(-1.0), true)


func _bounce(b: Dictionary, pad: float, dir: float) -> void:
	var off := clampf((b.pos.y - pad) / (PAD.y / 2), -1.0, 1.0)
	var speed := minf(b.vel.length() * 1.06, 480.0)
	b.vel = Vector2(dir, off * 0.9).normalized() * speed
	b.pos.x = 22.0 if dir > 0.0 else STAGE.x - 22.0


func _draw() -> void:
	for y in range(8, int(STAGE.y), 22):
		draw_rect(Rect2(STAGE.x / 2 - 1, y, 2, 10), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(12, _me - PAD.y / 2, PAD.x, PAD.y), Color(0.9, 0.9, 0.95))
	draw_rect(Rect2(STAGE.x - 12 - PAD.x, _bot - PAD.y / 2, PAD.x, PAD.y), Color(0.9, 0.5, 0.45))
	for b in _balls:
		nugget(b.pos, 7.0, Economy.color("gold"))
	text(Vector2(STAGE.x / 2 + 40, 22), str(score), 20, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 0)
	for i in lives:
		nugget(Vector2(18 + i * 16, 14), 5.0, Color(1, 0.4, 0.4))
	clock()
