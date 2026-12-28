class_name RankingScroll
extends Control
## Zone défilée du classement de fin (BoardRanking), sous les trois premiers qui restent fixes : ses lignes (list). Si
## elles ne tiennent pas, boucle : pause en haut, défilement à vitesse constante, pause en bas, fondu de la liste, retour
## en haut, fondu retour. Notre ligne (mine), si elle y est, reste toujours visible : une copie (pin) sur fond opaque
## prend sa place, bornée aux bords de la zone (collée en haut ou en bas quand la vraie en sort) ; elle ne fond jamais
## et glisse vers sa place du début pendant les fondus. Les lignes sont refaites à chaque changement du classement :
## décalage et phase vivent ici, gardés.

enum { TOP, ROLL, BOTTOM, OUT, IN }

const HOLD_TOP := 2.5  ## s en haut avant de défiler
const HOLD_END := 1.5  ## s en bas avant le fondu
const SPEED := 1.2  ## lignes par seconde
const FADE := 0.35  ## s par fondu

var list: VBoxContainer
var pin: PanelContainer  ## copie de notre ligne, au-dessus de la liste
var mine: Control  ## notre ligne dans list, transparente (pin la montre à sa place)
var _off := 0.0  ## décalage de la liste, en pixels
var _phase := TOP
var _t := 0.0
var _from := 0.0  ## place de pin au début du fondu


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(list)
	list.sort_children.connect(_place_pin)  # places des lignes connues : la copie suit aussitôt
	pin = PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = BoardRanking.BG
	pin.add_theme_stylebox_override("panel", bg)
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pin.visible = false
	add_child(pin)


## Avant de refaire les lignes.
func clear() -> void:
	for box in [list, pin]:
		for c in box.get_children():
			c.free()
	mine = null


## Lignes refaites : largeur de la colonne, notre ligne cachée sous sa copie.
func refilled() -> void:
	custom_minimum_size.x = list.get_combined_minimum_size().x
	if is_instance_valid(mine):
		mine.modulate.a = 0.0
	pin.visible = is_instance_valid(mine)


func step(delta: float) -> void:
	var h := list.get_combined_minimum_size().y
	list.size = Vector2(size.x, h)
	var over := maxf(h - size.y, 0.0)
	_t += delta
	match _phase:
		TOP:
			if over > 0.0 and _t >= HOLD_TOP:
				_go(ROLL)
		ROLL:
			_off += SPEED * h / maxf(list.get_child_count(), 1.0) * delta
			if _off >= over:
				_go(BOTTOM)
		BOTTOM:
			if _t >= HOLD_END:
				_from = _pin_y(_off)
				_go(OUT)
		OUT:
			if _t >= FADE:
				_off = 0.0
				_go(IN)
		IN:
			if _t >= FADE:
				_go(TOP)
	_off = clampf(_off, 0.0, over)
	list.position.y = -roundf(_off)  # au pixel près
	list.modulate.a = clampf(1.0 - _t / FADE if _phase == OUT else (_t / FADE if _phase == IN else 1.0), 0.0, 1.0)
	_place_pin()


func _go(phase: int) -> void:
	_phase = phase
	_t = 0.0


## La copie à la place de notre ligne, bornée à la zone ; pendant les fondus, de sa place en bas à celle du début.
func _place_pin() -> void:
	if not is_instance_valid(mine):
		return
	var y := _pin_y(_off)
	if _phase == OUT or _phase == IN:
		var k := (_t + (FADE if _phase == IN else 0.0)) / (2.0 * FADE)
		y = lerpf(_from, _pin_y(0.0), smoothstep(0.0, 1.0, k))
	pin.position = Vector2(0.0, roundf(y))
	pin.size = Vector2(size.x, mine.size.y)


func _pin_y(off: float) -> float:
	if not is_instance_valid(mine):  # notre ligne dans la tête fixe, ou pas de ligne à nous
		return 0.0
	return clampf(mine.position.y - off, 0.0, maxf(size.y - mine.size.y, 0.0))
