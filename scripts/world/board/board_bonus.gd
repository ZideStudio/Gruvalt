class_name BoardBonus
extends Control
## Page du grand écran (Board) pendant un bonus de la salle (Bonuses) : son icône, son nom, ce qu'il fait et le décompte,
## en très grand, une barre qui se vide au bas ; notre argent, le stockage et l'inventaire en petit, sur les bords. Fond
## animé, très lent (BoardRush, calm). En groupe, si l'on regarde la caméra d'un autre : un simple bandeau (band).

const HOT := 5.0  # dernières secondes : le décompte alterne de couleur
const SMALL := 30  # argent, stockage, inventaire
const EFFECT := 38  # ce que fait le bonus, réduit s'il dépasse la largeur du titre
const BAR := 10.0

var b: Board
var big := true
var _clock: Label
var _bar: ColorRect


func _init(board: Board, large := true) -> void:
	b = board
	big = large
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func build(board: Board) -> void:
	board.screen.root.add_child(BoardRush.new(true))
	(board.screen.root.get_child(-1) as Control).visible = true
	var page := BoardBonus.new(board)
	board.screen.root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Bandeau en haut de l'écran, par-dessus la caméra regardée.
static func band(board: Board) -> void:
	var page := BoardBonus.new(board, false)
	board.screen.root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var kind := b.world.bonuses.id
	if kind.is_empty():  # fini entre-temps : l'accueil arrive
		set_process(false)
		return
	if big:
		_large(kind)
	else:
		_band(kind)


func _large(kind: String) -> void:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	var pill := UiKit.pill(top)
	UiKit.icon(pill, "bill", SMALL)
	b.money_label = UiKit.label(pill, UiKit.money(GameState.money), SMALL)
	BoardStatus._vspace(column)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 36)
	column.add_child(row)
	UiKit.icon(row, Bonuses.title(kind).to_lower(), 150).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	var title := b.tr(Bonuses.title(kind))
	var room := b.res.x * 0.46
	UiKit.title(words, title, BoardAlert.fit(title, Vector2(room, 84)), Bonuses.COLOR.lightened(0.45))
	var effect := UiKit.label(words, b.tr(Bonuses.title(kind) + "_TEXT"), EFFECT, UiKit.TEXT)
	effect.add_theme_font_size_override("font_size", BoardAlert.fit_line(effect, effect.text, room, EFFECT))
	_clock = UiKit.title(row, b.world.bonuses.clock(), 120, Color.WHITE)
	_clock.custom_minimum_size.x = b.res.x * 0.2  # largeur fixe : la rangée ne tremble pas à chaque seconde
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	BoardStatus._vspace(column)
	b.stocks = HBoxContainer.new()
	b.stocks.add_theme_constant_override("separation", 12)
	column.add_child(b.stocks)
	stocks(b)
	_bar = ColorRect.new()
	_bar.color = Bonuses.COLOR
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)


func _band(kind: String) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.flat(Color(0.05, 0.015, 0.1, 0.9), 6))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	UiKit.icon(row, Bonuses.title(kind).to_lower(), 40)
	UiKit.label(row, b.tr(Bonuses.title(kind)), 34, Bonuses.COLOR.lightened(0.45))
	_clock = UiKit.label(row, b.world.bonuses.clock(), 34)


## Stockage (total) et inventaire (rempli/capacité), en petit : refaits quand ils changent.
static func stocks(board: Board) -> void:
	if not is_instance_valid(board.stocks):
		return
	for c in board.stocks.get_children():
		c.free()
	var n := 0
	for m in GameState.storage:
		n += int(GameState.storage[m].n)
	var parts := [["crate", str(n)]]
	if BoardStatus.show_bag():
		parts.append(["vacuum", "%d/%s" % [GameState.bag_count(), "∞" if GameState.overfill else str(GameState.bag_capacity())]])
	for p in parts:
		var pill := UiKit.pill(board.stocks)
		UiKit.icon(pill, p[0], SMALL)
		UiKit.label(pill, p[1], SMALL)


func _process(_delta: float) -> void:
	var on := b.world.bonuses
	if not on.running() or not is_instance_valid(_clock):
		return
	var text := on.clock()
	if _clock.text != text:
		_clock.text = text
		var hot := on.id != "vein" and on.left <= HOT and ceili(on.left) % 2 == 1
		_clock.add_theme_color_override("font_color", Bonuses.COLOR.lightened(0.3) if hot else Color.WHITE)
	if _bar:
		_bar.size = Vector2(size.x * clampf(on.left / on.span, 0.0, 1.0), BAR)
		_bar.position = Vector2(0.0, size.y - BAR)
