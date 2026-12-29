class_name ArBonus
extends PanelContainer
## Bonus de la salle (Bonuses) sur les lunettes RA (ArOverlay), en haut au centre, à la place du décompte d'un boss
## (jamais en même temps) : icône, nom et temps restant ; estompé tant qu'une épreuve commune le met en pause.

const TIME_FONT := 18
const FONT := 11

var w: MineFloor
var _icon: Icon
var _name: Label
var _time: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ArOverlay.style())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = ArOverlay.MARGIN
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	_icon = UiKit.icon(row, "bonus_frenzy", 24)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", -2)
	row.add_child(col)
	_name = UiKit.label(col, "", FONT, Bonuses.COLOR.lightened(0.45))
	_time = UiKit.label(col, "", TIME_FONT)


func _process(_delta: float) -> void:
	if not visible or not w.bonuses.running():
		return
	var kind := Bonuses.title(w.bonuses.id)
	if _icon.kind != kind.to_lower():
		_icon.kind = kind.to_lower()
		_icon.queue_redraw()
	_name.text = tr(kind)
	_time.text = w.bonuses.clock()
	modulate.a = 0.5 if w.bonuses.halted() else 1.0
