class_name TerminalCosmetics
extends RefCounted
## Page Cosmétiques du terminal : six onglets (salle, ascenseur, les outils dans l'ordre de leurs emplacements,
## GameState.tools, puis le Roombot ; icône à gauche, nom à droite, en petit pour tenir sur une ligne ; un outil qui
## n'apparaît pas encore aux améliorations, TerminalUpgrades.shown, reste brouillé), puis les skins de l'onglet en cartes (SkinCard) : par sections pour la salle et l'ascenseur (standard,
## saisonnier) ; pour un outil, ses skins puis ses animations de déploiement (Cosmetics.deploy), ou ses skins seuls.

const NAMES := {"room": "COS_ROOM", "elevator": "COS_ELEVATOR", "pickaxe": "PICKAXE", "bucket": "BUCKET", "vacuum": "VACUUM",
	"roombot": "ROOMBOT"}
const ALWAYS := ["room", "elevator"]  # onglets toujours ouverts
const TAB_TEXT := 8  # taille du nom des onglets
const SECTIONS := ["standard", "seasonal"]
const COLUMNS := 5

static var _kept := ["", 0.0]  # [onglet, défilement] : gardé quand la page se refait sur le même onglet (un skin
# équipé), oublié en changeant d'onglet ou en rouvrant la page


static func is_open(slot: String) -> bool:
	return slot in ALWAYS or slot in TerminalUpgrades.shown()


static func build(t: Terminal) -> void:
	var slot := t.sub if t.sub in NAMES and is_open(t.sub) else "room"
	if t.sub != slot:  # page rouverte (Terminal.go) : en haut ; l'onglet retenu pour les prochaines mises à jour
		_kept = ["", 0.0]
		t.sub = slot
	t.tail = t.tr(NAMES[slot]).to_upper()
	var mine := Cosmetics.news_keys().filter(func(k): return k.begins_with(slot + ":") or k.begins_with(slot + "_deploy:"))
	for k in mine:
		t.news.see("cos:" + k)
	var pend := TerminalNews.pending(["cos:"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	t.content.add_child(row)
	for id in _order():
		_tab(t, row, id, id == slot, pend.any(func(k): return k.begins_with("cos:%s:" % id) or k.begins_with("cos:%s_deploy:" % id)))
	var col := TerminalKit.scroller(t.content, 4)
	var bar: WeakRef = weakref((col.get_parent() as ScrollContainer).get_v_scroll_bar())  # la page a pu être refaite entre-temps
	var at: float = _kept[1] if _kept[0] == slot else 0.0
	col.get_tree().create_timer(0.0).timeout.connect(func() -> void:  # une fois la page mise en page
		var b: ScrollBar = bar.get_ref()
		if b:
			b.value = at
			b.value_changed.connect(func(v: float) -> void: _kept = [slot, v]))
	var anims := Cosmetics.deploy(slot)
	if not anims.is_empty():
		TerminalKit.title(t, t.tr("COS_SKINS").to_upper(), col, 10)
		_grid(t, col, slot, Cosmetics.skins(slot))
		TerminalKit.title(t, t.tr("COS_DEPLOY").to_upper(), col, 10)
		_grid(t, col, anims, Cosmetics.skins(anims))
		return
	if not Cosmetics.seasonal(slot):
		_grid(t, col, slot, Cosmetics.skins(slot))
		return
	for sec in SECTIONS:
		var list := Cosmetics.skins(slot).filter(func(s): return s.has("season") == (sec == "seasonal"))
		TerminalKit.title(t, t.tr("COS_" + sec.to_upper()).to_upper(), col, 10)
		_grid(t, col, slot, list)


## Onglets : salle et ascenseur, les outils dans l'ordre de leurs emplacements (GameState.tools), le reste.
static func _order() -> Array:
	var tools := GameState.tools.filter(func(id): return id in Cosmetics.slots())
	var rest := Cosmetics.slots().filter(func(id): return not id in tools)
	return rest.filter(func(id): return id in ALWAYS) + tools + rest.filter(func(id): return not id in ALWAYS)


static func _tab(t: Terminal, row: Control, id: String, on: bool, dot: bool) -> void:
	var open := is_open(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 26)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not open
	b.modulate = Color(1, 1, 1, 1.0 if on else 0.6) if open else Color(0.45, 0.45, 0.5)
	b.pressed.connect(func() -> void:
		t.sub = id
		_kept = ["", 0.0]  # nouvel onglet : en haut
		t.news.leave()
		t._queue(2))
	row.add_child(b)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 2)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var icon := Icon.new(id)
	icon.custom_minimum_size = Vector2(16, 16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not open:
		icon.modulate = Color(0, 0, 0, 0.9)
	line.add_child(icon)
	var name := t.tr(NAMES[id]).to_upper()
	if open:
		var l := Label.new()
		l.text = name
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", UiKit.size(TAB_TEXT))
		line.add_child(l)
	else:
		Scramble.make(line, name, TAB_TEXT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if dot and not on:
		NotifDot.on(b)
	t.describe(b, name if open else t.tr("TAB_LOCKED") % Economy.unlock_at(id)[1])


static func _grid(t: Terminal, parent: Control, slot: String, list: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	for s in list:
		SkinCard.make(t, grid, slot, s, t.news.fresh("cos:%s:%s" % [slot, s.id]))
	for k in (COLUMNS - list.size() % COLUMNS) % COLUMNS:  # cases vides : les cartes gardent leur largeur
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(gap)
