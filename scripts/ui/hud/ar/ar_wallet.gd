class_name ArWallet
extends PanelContainer
## Argent des lunettes RA (ArOverlay), en haut à gauche : billet et montant qui roule (Roll). Un gain d'épreuve s'écrit
## à côté, « +X » en vert (« -X » en rouge pour une perte) et sa mention, puis s'efface : le grand écran en fait autant
## en grand (BoardStatus.reward). Pastille rouge (NotifDot) sur le billet tant que le terminal a du non-lu (ArAlerts).

const REWARD := Color(0.45, 0.95, 0.5)
const LOSS := Color(0.95, 0.35, 0.3)
const SHOW := 4.0  # durée d'un gain affiché (s)

var w: MineFloor
var _money: Label
var _bill: Icon
var _dot: NotifDot
var _gain: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_theme_stylebox_override("panel", ArOverlay.style())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var holder := Control.new()  # le billet, et la pastille par-dessus son coin
	holder.custom_minimum_size = Vector2(16, 16)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(holder)
	_bill = Icon.new("bill")
	_bill.size = Vector2(16, 16)
	holder.add_child(_bill)
	_money = UiKit.label(row, UiKit.money(GameState.money), 16)
	_gain = VBoxContainer.new()
	_gain.add_theme_constant_override("separation", -4)
	_gain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_gain)


## Pastille du non-lu du terminal sur le billet (ArAlerts).
func news(on: bool) -> void:
	if on == is_instance_valid(_dot):
		return
	if on:
		_dot = NotifDot.on(_bill.get_parent(), 2.5)
	else:
		_dot.queue_free()
		_dot = null


## Gain (ou perte) à côté du montant ; caption et note déjà traduites.
func gain(amount: float, caption: String, note := "") -> void:
	for c in _gain.get_children():
		c.free()
	var c := REWARD if amount > 0.0 else LOSS
	UiKit.label(_gain, ("+" if amount > 0.0 else "") + UiKit.money(amount), 14, c)
	UiKit.label(_gain, caption + ("" if note.is_empty() else " · " + note), 10, c.darkened(0.2))
	_gain.modulate.a = 1.0
	var t := _gain.create_tween()
	t.tween_interval(SHOW)
	t.tween_property(_gain, "modulate:a", 0.0, 0.6)
	t.tween_callback(func() -> void:
		for k in _gain.get_children():
			k.queue_free())


func _process(_delta: float) -> void:
	Roll.to(_money, GameState.money, UiKit.money)
