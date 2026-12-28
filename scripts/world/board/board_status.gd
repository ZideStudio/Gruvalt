class_name BoardStatus
extends RefCounted
## Accueil du grand écran (Board) : nom en haut à gauche (et nos jauges de besoins vitaux, BoardNeeds), argent en très grand au centre, puis en bas deux blocs
## distincts : le stockage personnel à gauche, l'inventaire à droite ; dans chacun, l'intitulé (et le remplissage de
## l'inventaire) en haut, puis les pépites et leurs nombres en ligne, ou « Vide ». Après un boss ou une épreuve, le gain (ou la
## perte) s'affiche à côté de l'argent, qui va jusqu'au nouveau total, puis la mention s'efface.

const REWARD := Color(0.45, 0.95, 0.5)
const LOSS := Color(1.0, 0.36, 0.3)


static func build(b: Board, parent: Control) -> void:
	var column := VBoxContainer.new()
	parent.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 40)
	column.add_child(head)
	var who := UiKit.label(head, b.rival.get("name", GameState.player_name()), 48, UiKit.DIM)
	who.clip_text = true  # long pseudo Steam : coupé avec points de suspension, l'écran ne s'élargit pas
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # coupé, il n'a plus de largeur propre : sans ça, la rangée l'écrase à rien
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if b.rival.is_empty():
		head.add_child(BoardNeeds.new())  # nos besoins vitaux, petits, à droite du pseudo (phase 2)
	_vspace(column)
	var center := HBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 24)
	column.add_child(center)
	b.money_label = UiKit.logo(center, UiKit.money(b.rival.get("money", GameState.money)), 120)
	UiKit.icon(center, "bill", 120)
	_vspace(column)
	b.stocks = HBoxContainer.new()
	b.stocks.add_theme_constant_override("separation", 16)
	column.add_child(b.stocks)
	refresh(b)


static func _vspace(parent: Control) -> void:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(c)


## Les deux blocs du bas, reconstruits quand l'inventaire ou le stockage change ; le nôtre sans inventaire tant que
## ni le seau ni l'aspistolet ne sont débloqués (show_bag).
static func refresh(b: Board) -> void:
	if not is_instance_valid(b.stocks):
		return
	for c in b.stocks.get_children():
		c.free()
	var mine := b.rival.is_empty()
	_panel(b, "crate", b.tr("STORAGE"), _counts(GameState.storage) if mine else b.rival.get("storage", {}))
	if mine and not show_bag():
		return
	var fill := "%d/%d" % [GameState.bag_count(), GameState.bag_capacity()] if mine else ""
	_panel(b, "vacuum", b.tr("INVENTORY"), _counts(GameState.inventory) if mine else b.rival.get("bag", {}), fill)


static func show_bag() -> bool:
	return GameState.bucket_unlocked() or GameState.vacuum_unlocked()


static func _counts(d: Dictionary) -> Dictionary:
	var out := {}
	for m in d:
		out[m] = int(d[m].n)
	return out


## Un bloc : icône et intitulé (et remplissage), puis dessous une pastille par matériau (du plus rare au plus commun).
static func _panel(b: Board, icon: String, title: String, items: Dictionary, fill := "") -> void:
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
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	box.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	column.add_child(head)
	UiKit.icon(head, icon, 40)
	UiKit.label(head, title, 24, UiKit.DIM)
	if not fill.is_empty():
		UiKit.label(head, fill, 24, UiKit.TEXT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	if items.is_empty():
		UiKit.label(row, b.tr("EMPTY"), 26, UiKit.DIM.darkened(0.3))
	for m in Stash.order(items):
		var pill := UiKit.pill(row)
		UiKit.icon(pill, "cube", 26, Economy.color(m))
		UiKit.label(pill, str(int(items[m])), 26)


## Gain (boss, épreuve) : « +X » et sa mention apparaissent à côté de l'argent, qui part de before et monte jusqu'au
## total ; une perte (« -X », en rouge) le fait descendre ; note, déjà traduite : une ligne de plus, plus petite (bonus
## de groupe). La mention s'efface ensuite. Les pauses laissent lire.
static func reward(b: Board, amount: float, before: float, caption := "BOSS_REWARD", note := "") -> void:
	var money := b.money_label
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -6)
	money.get_parent().add_child(box)
	b.reward_box = box
	var c := REWARD if amount > 0.0 else LOSS
	UiKit.label(box, ("+" if amount > 0.0 else "") + UiKit.money(amount), 68, c)
	UiKit.label(box, b.tr(caption), 26, c.darkened(0.2))
	if not note.is_empty():  # déjà traduite (bonus de groupe)
		UiKit.label(box, note, 18, c.darkened(0.35))
	box.modulate.a = 0.0
	b.counting = true
	money.text = UiKit.money(before)
	var count := func(v: float): money.text = UiKit.money(v)
	var done := func():
		b.counting = false
		Roll.snap(money, GameState.money, UiKit.money)
	var t := box.create_tween()  # meurt avec la page si elle est reconstruite (qui remet counting à faux)
	t.tween_property(box, "modulate:a", 1.0, 0.5)
	t.tween_interval(1.3)
	t.tween_method(count, before, before + amount, 2.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(done)
	t.tween_interval(1.8)
	t.tween_property(box, "modulate:a", 0.0, 0.8)
	t.tween_callback(box.queue_free)
	t.tween_callback(b.reward_done)
