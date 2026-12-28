class_name ArMarket
extends PanelContainer
## Cours de la Bourse des lunettes RA (ArOverlay), petit, à la place de l'InfoPanel (même coin) : l'un ou l'autre, la
## carte d'information passe devant. Sans titre ni nom : par minerai coté, sa pépite, son prix et sa flèche
## (MarketChart, en petit) ; deux colonnes, la première moitié des minerais à gauche, le reste à droite ; dessous, la
## pénurie en cours (Shortage) et son temps restant, dorés comme son prix. Un nouveau cours fait briller le bloc.

const ICON := 10
const FONT := 11
const ARROW_P := 1.0  # pixel de la flèche
const ARROW_H := 10.0

var _rev := -1
var _count := -1
var _box := VBoxContainer.new()
var _cols := HBoxContainer.new()
var _short: HBoxContainer  # ligne de la pénurie
var _clock: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ArOverlay.style())
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -ArOverlay.MARGIN
	offset_left = -ArOverlay.MARGIN
	offset_top = ArOverlay.MARGIN
	_cols.add_theme_constant_override("separation", 10)
	_cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 1)
	add_child(_box)
	_box.add_child(_cols)


func _process(_delta: float) -> void:
	var ores := Market.ores()
	if is_instance_valid(_clock):
		_clock.text = Shortage.clock()
	if Market.rev == _rev and ores.size() == _count:
		return
	if _rev >= 0 and Market.rev != _rev:
		var t := create_tween()  # nouveau cours : le bloc brille un instant
		t.tween_property(self, "modulate", Color(1.6, 1.6, 1.6, modulate.a), 0.12)
		t.tween_property(self, "modulate", Color(1, 1, 1, modulate.a), 0.5)
	_rev = Market.rev
	_count = ores.size()
	for c in _cols.get_children():
		c.free()
	var half := ceili(ores.size() / 2.0)
	for k in 2:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cols.add_child(col)
		for m in ores.slice(k * half, (k + 1) * half):
			_row(col, m)
	_shortage()


## « [fer] PÉNURIE 9:42 », sous les cours ; rien sans pénurie.
func _shortage() -> void:
	if is_instance_valid(_short):
		_short.free()
	var m := Shortage.ore()
	if m.is_empty():
		return
	_short = HBoxContainer.new()
	_short.alignment = BoxContainer.ALIGNMENT_END
	_short.add_theme_constant_override("separation", 3)
	_short.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_short)
	UiKit.icon(_short, "cube", ICON, Economy.color(m)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiKit.label(_short, tr("SHORTAGE"), FONT, MarketChart.GOLD)
	_clock = UiKit.label(_short, Shortage.clock(), FONT, MarketChart.GOLD)


func _row(col: VBoxContainer, m: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	UiKit.icon(row, "cube", ICON, Economy.color(m)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var price := UiKit.label(row, UiKit.money(Market.price(m, float(Economy.mat(m).value))), FONT)
	if m == Shortage.ore():
		price.modulate = MarketChart.GOLD
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # le prix le plus long fait la colonne : flèches alignées
	row.add_child(MarketChart.arrow(Market.change(m), ARROW_P, ARROW_H))
