class_name ShakeGauge
extends Control
## Jauge de la secousse du seau (BucketShake), sous le réticule pendant le versement, seulement après un achat de
## « vitesse de vidage » : une barre en pixels qui se remplit avec l'efficacité (power, pleine en bucket_shake[2] s de
## bonne secousse), entre deux flèches. Bien secoué de gauche à droite : verte, la flèche du côté atteint s'allume ;
## secoué de haut en bas : rouge, flèches comprises ; immobile : blanche, les flèches clignotent tour à tour pour
## montrer le geste. Cachée avec le HUD.

const BAR := Vector2i(36, 3)
const DOWN := 14  # sous le réticule (px)
const GAP := 2  # entre la barre et une flèche (px)
const GOOD := Color(0.45, 0.9, 0.4)
const LIT := 0.2  # une flèche reste allumée après un aller compté (s)
const BLINK := 350  # alternance des flèches, immobile (ms)

var power := 0.0
var state := 0  # 1 bien secoué, −1 dans le mauvais sens, 0 immobile
var _lit := [-INF, -INF]  # dernier aller compté vers la gauche, vers la droite (s)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


## À chaque image du versement (Bucket) ; side : sens d'un aller qui vient de compter (BucketShake.update).
func show_shake(amount: float, now_state: int, side: int) -> void:
	power = amount
	state = now_state
	if side != 0:
		_lit[0 if side > 0 else 1] = Time.get_ticks_msec() / 1000.0
	visible = Settings.get_value("hud")
	if visible:
		queue_redraw()


func _draw() -> void:
	var c := Vector2i(size / 2)
	var at := Vector2i(c.x - BAR.x / 2, c.y + DOWN)
	draw_rect(Rect2i(at - Vector2i.ONE, BAR + Vector2i(2, 2)), Color(0, 0, 0, 0.55))
	var full := power >= 1.0
	var col := GOOD if state > 0 else (InfoPanel.RED if state < 0 else UiKit.TEXT)
	if full and state > 0:
		col.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.018)  # pleine : elle scintille, comme ThrowCharge
	var w := roundi(BAR.x * power)
	if w > 0:
		draw_rect(Rect2i(at, Vector2i(w, BAR.y)), col)
	var mid := at.y + BAR.y / 2
	_arrow(at.x - 1 - GAP, mid, -1, _arrow_color(0))
	_arrow(at.x + BAR.x + GAP, mid, 1, _arrow_color(1))


func _arrow_color(i: int) -> Color:
	if Time.get_ticks_msec() / 1000.0 - float(_lit[i]) < LIT:
		return GOOD
	if state < 0:
		return InfoPanel.RED
	if state == 0 and (Time.get_ticks_msec() / BLINK) % 2 == i:
		return UiKit.TEXT
	return Color(UiKit.DIM, 0.6)


## Flèche en pixels, pointe vers dir (−1 gauche, 1 droite) ; x : la colonne au plus près de la barre.
func _arrow(x: int, mid: int, dir: int, col: Color) -> void:
	for k in 3:  # colonnes de 5, 3 et 1 px vers la pointe
		var h := 5 - 2 * k
		draw_rect(Rect2i(x + dir * k, mid - h / 2, 1, h), col)
