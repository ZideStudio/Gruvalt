class_name BoardMissions
extends RefCounted
## Missions en haut à droite du grand écran (Board) : combien de celles de l'étage sont finies (« 3/5 », toujours là), puis
## celles épinglées au terminal (★, Missions.pinned) : intitulé, jauge et compte de chacune ; plus petites quand l'écran
## montre la caméra d'un autre joueur (BoardGroup). Les nôtres seulement : rien ne passe par le réseau. Les jauges suivent
## la progression sans tout reconstruire.

const FILL := Color(0.45, 0.95, 0.5)
const DONE := Color(1.0, 0.85, 0.3)


static func build(b: Board, compact: bool) -> void:
	b.missions_box = null
	var pins := Missions.pinned()
	var k := FloorMissions.tally()
	if not b.rival.is_empty() or (pins.is_empty() and k.y == 0):
		return
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.screen.root.add_child(area)
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP]:
		area.set_offset(side, 22)
	for side in [SIDE_RIGHT, SIDE_BOTTOM]:
		area.set_offset(side, -22)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiKit.PANEL, 0.85)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(4 if compact else 6)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1 if compact else 3)
	col.theme = Theme.new()  # les intitulés (texte et icônes) prennent cette taille : petits, loin de l'argent
	col.theme.default_font_size = UiKit.size(9 if compact else 12)
	panel.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	UiKit.icon(head, "missions", 10 if compact else 14)
	UiKit.label(head, b.tr("TERM_MISSIONS").to_upper(), 8 if compact else 11, UiKit.DIM)
	if k.y > 0:
		UiKit.label(head, "%d/%d" % [k.x, k.y], 8 if compact else 11, DONE if k.x >= k.y else UiKit.TEXT)
	var bars := {}
	var width := 130.0 if compact else 190.0
	for m in pins:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		col.add_child(row)
		var name := UiKit.rich(row, TerminalMissions.title(b, m), 9 if compact else 13)
		name.custom_minimum_size.x = width
		name.clip_contents = true
		var count := UiKit.label(row, TerminalMissions.count(m), 8 if compact else 11, UiKit.TEXT)
		var bar := TerminalMissionRow.bar(0.0, Vector2(width + 40, 2 if compact else 3))
		col.add_child(bar)
		bars[m.id] = [bar.get_child(0), count, width + 40]
		_paint(m, bars[m.id])
	area.set_meta("ids", _shown(pins))
	area.set_meta("bars", bars)
	area.set_meta("compact", compact)
	b.missions_box = area


## Progression : jauges et comptes à jour ; autres missions épinglées, tout est refait.
static func refresh(b: Board) -> void:
	var box := b.missions_box
	var pins := Missions.pinned()
	if not is_instance_valid(box):
		if b.page == "status":
			build(b, b._watching())
		return
	if box.get_meta("ids") != _shown(pins):
		var compact: bool = box.get_meta("compact")
		box.free()
		build(b, compact)
		return
	var bars: Dictionary = box.get_meta("bars")
	for m in pins:
		_paint(m, bars[m.id])


## Ce qui demande de tout refaire : les missions épinglées, celles de l'étage finies.
static func _shown(pins: Array) -> Array:
	return pins.map(func(m): return m.id) + [FloorMissions.tally()]


static func _paint(m: Dictionary, parts: Array) -> void:
	var k := clampf(float(m.n) / maxf(1.0, float(m.goal)), 0.0, 1.0)
	var front: ColorRect = parts[0]
	var label: Label = parts[1]
	if label.has_meta("roll"):  # déjà affichée : la barre et le compte roulent (Roll)
		front.create_tween().tween_property(front, "size:x", parts[2] * k, Roll.TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		front.size.x = parts[2] * k
	front.color = DONE if k >= 1.0 else FILL
	var kind: String = m.kind
	var goal: float = m.goal
	Roll.to(label, float(m.n), func(v: float) -> String: return TerminalMissions.count({"kind": kind, "n": v, "goal": goal}))
