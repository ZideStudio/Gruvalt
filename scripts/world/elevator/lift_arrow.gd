class_name LiftArrow
extends Sprite3D
## Flèche de l'indicateur d'étage, au linteau de la cabine, en points de LED comme dans les vrais ascenseurs : elle
## défile dans le sens du trajet et s'éteint peu après l'arrêt. Le sens vient de la hauteur de la cabine (`track`),
## qu'on l'ait sous les yeux ou qu'elle arrive par le réseau (SpectateLift) : la même pour la chute du 0.

const SHAPE := ["...#...", "..###..", ".#####.", "#######", "..###..", "..###..", "..###..", "..###.."]
const GAP := 4  # rangées vides entre deux flèches
const ROWS := 10  # hauteur de la fenêtre
const DOT := 0.0095  # pas d'un point (m), celui des pixels du numéro
const RATE := 12.0  # rangées par seconde à l'allure normale ; jusqu'au triple en chute
const MOVING := 0.15  # vitesse (m/s) à partir de laquelle la cabine roule
const HOLD := 0.8  # allumée encore après l'arrêt : rebond, échantillons espacés du réseau
const JUMP := 10.0  # écart de hauteur ignoré : cabine replacée, pas transportée
const SHIFT := -0.035  # numéro décalé (m) pour laisser la place à la flèche ; centré sans elle

var dir := 0  # 1 : monte, -1 : descend, 0 : éteinte
var number: Label3D  # numéro de l'étage, à côté
var _image := Image.create_empty(SHAPE[0].length(), ROWS, false, Image.FORMAT_RGBA8)
var _scroll := 0.0
var _row := -1
var _hold := 0.0
var _rate := RATE
var _last_y := NAN
var _last_t := 0


func _init() -> void:
	texture = ImageTexture.create_from_image(_image)
	pixel_size = DOT
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	visible = false


func _ready() -> void:
	set_process(false)  # ne tourne que pendant un trajet


## Hauteur de la cabine, à chaque image ou à chaque message reçu.
func track(y: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - _last_t) / 1e6
	var dy := y - _last_y
	_last_y = y
	_last_t = now
	if is_nan(dy) or absf(dy) > JUMP or dt <= 0.0:
		return
	var speed := absf(dy) / dt
	var d := int(signf(dy))
	if speed < MOVING or (dir != 0 and d != dir):
		return  # au rebond de l'arrivée, le recul ne retourne pas la flèche
	_hold = HOLD
	_rate = RATE * clampf(speed / 4.0, 1.0, 3.0)
	if dir != d:
		dir = d
		_scroll = SHAPE.size() + GAP - 1  # première flèche entière, centrée
		_row = -1
		visible = true
		set_process(true)
		_slide_number(SHIFT)


func _process(delta: float) -> void:
	_hold -= delta
	if _hold <= 0.0:
		dir = 0
		visible = false
		set_process(false)
		_slide_number(0.0)
		return
	_scroll += delta * _rate
	var row := int(_scroll) % (SHAPE.size() + GAP)
	if row != _row:
		_row = row
		_paint()


## Chaque pas décale le motif d'une rangée vers le haut ; en descente, l'image retournée.
func _paint() -> void:
	var period := SHAPE.size() + GAP
	for r in ROWS:
		var src := (r + _row) % period
		var y := r if dir > 0 else ROWS - 1 - r
		for c in _image.get_width():
			var on: bool = src < SHAPE.size() and SHAPE[src][c] == "#"
			_image.set_pixel(c, y, Color.WHITE if on else Color.TRANSPARENT)
	(texture as ImageTexture).update(_image)


func _slide_number(x: float) -> void:
	if number:
		number.create_tween().tween_property(number, "position:x", x, 0.35) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
