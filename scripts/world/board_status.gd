class_name BoardStatus
extends RefCounted
## Accueil du grand écran (Board) : nom en haut à gauche, argent en très grand au centre, puis en bas deux blocs
## distincts : le stockage personnel à gauche, l'inventaire à droite. Après un boss, la récompense s'affiche à côté
## de l'argent, qui monte jusqu'au nouveau total, puis la mention s'efface.

const REWARD := Color(0.45, 0.95, 0.5)


static func build(b: Board, parent: Control) -> void:
	var column := VBoxContainer.new()
	parent.add_child(column)
	UiKit.label(column, b.rival.get("name", GameState.player_name()), 48, UiKit.DIM)
	_vspace(column)
	var center := HBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 24)
	column.add_child(center)
	b.money_label = UiKit.title(center, UiKit.money(b.rival.get("money", GameState.money)), 120)
	UiKit.icon(center, "bill", 120)
	_vspace(column)
	b.stocks = HBoxContainer.new()
	b.stocks.add_theme_constant_override("separation", 16)
	column.add_child(b.stocks)
	refresh(b)
	var gear := Button.new()
	gear.custom_minimum_size = Vector2(64, 64)
	gear.add_theme_stylebox_override("normal", UiKit.flat(Color(0, 0, 0, 0), 32))
	gear.add_theme_stylebox_override("hover", UiKit.flat(Color(1, 1, 1, 0.1), 32))
	gear.add_theme_stylebox_override("pressed", UiKit.flat(Color(1, 1, 1, 0.18), 32))
	var icon := Icon.new("gear", UiKit.DIM)
	gear.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gear.pressed.connect(b.open_menu)
	b.screen.root.add_child(gear)
	gear.position = Vector2(b.res) - Vector2(86, 86)  # coin bas droit de l'écran


static func _vspace(parent: Control) -> void:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(c)


## Les deux blocs du bas, reconstruits quand l'inventaire ou le stockage change.
static func refresh(b: Board) -> void:
	if not is_instance_valid(b.stocks):
		return
	for c in b.stocks.get_children():
		c.free()
	var mine := b.rival.is_empty()
	_panel(b, "crate", b.tr("STORAGE"), _counts(GameState.storage) if mine else b.rival.get("storage", {}))
	var title := b.tr("INVENTORY")
	if mine:
		title += "  %d/%d" % [GameState.bag_count(), GameState.bag_capacity()]
	_panel(b, "vacuum", title, _counts(GameState.inventory) if mine else b.rival.get("bag", {}))


static func _counts(d: Dictionary) -> Dictionary:
	var out := {}
	for m in d:
		out[m] = int(d[m].n)
	return out


## Un bloc : icône, intitulé, puis une pastille par matériau (du plus rare au plus commun).
static func _panel(b: Board, icon: String, title: String, items: Dictionary) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.04)
	style.border_color = Color(1, 1, 1, 0.12)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 14
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", style)
	b.stocks.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	UiKit.icon(row, icon, 40)
	UiKit.label(row, title, 24, UiKit.DIM)
	if items.is_empty():
		UiKit.label(row, b.tr("EMPTY"), 26, UiKit.DIM.darkened(0.3))
	for m in GameState.order(items):
		var pill := UiKit.pill(row)
		UiKit.icon(pill, "cube", 26, Economy.color(m))
		UiKit.label(pill, str(int(items[m])), 26)


## Récompense de boss : « +X » et sa mention apparaissent à côté de l'argent, qui part de before et monte jusqu'au
## total ; la mention s'efface ensuite. Les pauses laissent le temps de lire.
static func reward(b: Board, amount: float, before: float) -> void:
	var money := b.money_label
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -6)
	money.get_parent().add_child(box)
	UiKit.label(box, "+" + UiKit.money(amount), 68, REWARD)
	UiKit.label(box, b.tr("BOSS_REWARD"), 26, REWARD.darkened(0.2))
	box.modulate.a = 0.0
	b.counting = true
	money.text = UiKit.money(before)
	var count := func(v: float): money.text = UiKit.money(v)
	var done := func():
		b.counting = false
		money.text = UiKit.money(GameState.money)
	var t := box.create_tween()  # meurt avec la page si elle est reconstruite (qui remet counting à faux)
	t.tween_property(box, "modulate:a", 1.0, 0.5)
	t.tween_interval(1.3)
	t.tween_method(count, before, before + amount, 2.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(done)
	t.tween_interval(1.8)
	t.tween_property(box, "modulate:a", 0.0, 0.8)
	t.tween_callback(box.queue_free)
