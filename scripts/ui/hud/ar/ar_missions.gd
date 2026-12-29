class_name ArMissions
extends PanelContainer
## Missions des lunettes RA (ArOverlay), en bas à droite : combien de celles de l'étage sont finies, puis les épinglées
## (Missions.pinned) : intitulé, compte et fine jauge de chacune, dorée une fois finie, comme en haut à droite du grand
## écran (BoardMissions).

const WIDTH := 120.0  # intitulé, rogné au-delà
const FONT := 10
const REFRESH := 0.5  # écart entre deux relevés de la progression (s)

var _ids := []
var _bars := {}  # id -> [jauge, compte]
var _col := VBoxContainer.new()
var _wait := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ArOverlay.style())
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_right = -ArOverlay.MARGIN
	offset_left = -ArOverlay.MARGIN
	offset_bottom = -ArOverlay.MARGIN
	offset_top = -ArOverlay.MARGIN
	_col.add_theme_constant_override("separation", 2)
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.theme = Theme.new()  # intitulés (texte et icônes) à cette taille
	_col.theme.default_font_size = UiKit.size(FONT)
	add_child(_col)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = REFRESH
	var pins := Missions.pinned()
	var ids := BoardMissions._shown(pins)
	if ids != _ids:
		_build(pins)
		_ids = ids
	for m in pins:
		var parts: Array = _bars[m.id]
		var k := clampf(float(m.n) / maxf(1.0, float(m.goal)), 0.0, 1.0)
		var front: ColorRect = parts[0]
		front.size.x = (WIDTH + 30.0) * k
		front.color = BoardMissions.DONE if k >= 1.0 else BoardMissions.FILL
		var kind: String = m.kind
		var goal: float = m.goal
		Roll.to(parts[1], float(m.n), func(v: float) -> String: return TerminalMissions.count({"kind": kind, "n": v, "goal": goal}))


func _build(pins: Array) -> void:
	for c in _col.get_children():
		c.free()
	_bars = {}
	var k := FloorMissions.tally()
	if k.y > 0:
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 6)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_col.add_child(head)
		UiKit.icon(head, "missions", 9).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiKit.label(head, "%d/%d" % [k.x, k.y], FONT, BoardMissions.DONE if k.x >= k.y else UiKit.TEXT)
	for m in pins:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_col.add_child(row)
		UiKit.icon(row, "star_full", 9).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var name := UiKit.rich(row, TerminalMissions.title(self, m), FONT)
		name.custom_minimum_size.x = WIDTH - 15.0
		name.clip_contents = true
		var count := UiKit.label(row, TerminalMissions.count(m), FONT, UiKit.TEXT)
		var bar := TerminalMissionRow.bar(0.0, Vector2(WIDTH + 30.0, 2))
		_col.add_child(bar)
		_bars[m.id] = [bar.get_child(0), count]
