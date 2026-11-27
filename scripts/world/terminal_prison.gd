class_name TerminalPrison
extends RefCounted
## Registre › Prison (Terminal), phase en cours seulement, en deux onglets. Étages : à gauche, la tour de la prison,
## du 0 en haut au plus profond en bas, chaque étage surmonté de son étage de maintenance (deux fois plus haut
## au-dessus d'un boss découvert), par fenêtre de WINDOW étages (▲▼) ; à droite, la fiche de l'étage choisi (par défaut
## celui où l'on est) : grille, minerais, épreuves, boss, prix, déblocages, nos chiffres. Pas encore découvert :
## « informations non récoltées », boss compris. Général : nos totaux de toute la partie (Journal).

const WINDOW := 8  # étages visibles dans la tour
const BLOCK := Vector2(64, 14)
const MAINT := 3.0  # hauteur d'un étage de maintenance (px), deux fois plus au-dessus d'un boss
const BOSS_EDGE := Color(1, 0.35, 0.3)


## Étage choisi : [phase, étage] ; par défaut celui où l'on est.
static func selected(t: Terminal) -> Array:
	if t.path.size() > 2:
		var parts: PackedStringArray = str(t.path[2]).split(":")
		if parts.size() == 2 and int(parts[0]) == GameState.phase:
			return [int(parts[0]), int(parts[1])]
	return [GameState.phase, GameState.floor_num]


static func short(t: Node, key: String) -> String:
	var parts := key.split(":")
	return (t.tr("FLOOR_N") % int(parts[1])).to_upper() if parts.size() == 2 else key


static func build(t: Terminal) -> void:
	var general := t.sub == "general"
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	t.content.add_child(top)
	for g in [false, true]:
		var b := Button.new()
		b.text = " %s " % t.tr("PRISON_GENERAL" if g else "PRISON_FLOORS").to_upper()
		b.modulate = Color.WHITE if g == general else Color(1, 1, 1, 0.6)
		b.pressed.connect(func() -> void:
			t.sub = "general" if g else ""
			t.path = ["registry", "prison"]  # Étages : retour à l'étage où l'on est
			t.page = 0
			t._queue(2))
		top.add_child(b)
		if not g and general and TerminalNews.any(["floor:"]):
			NotifDot.on(b)
	if general:
		t.tail = t.tr("PRISON_GENERAL").to_upper()
		TerminalPrisonStats.build(t, TerminalKit.scroller(t.content))
		return
	var sel := selected(t)
	var p: int = sel[0]
	var f: int = sel[1]
	if FloorFacts.is_discovered(p, f):
		t.news.see("floor:%d:%d" % [p, f])
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	t.content.add_child(row)
	_tower(t, row, p, f)
	TerminalPrisonFacts.build(t, TerminalKit.scroller(row), p, f)  # fiche qui défile si elle est longue


## Tour de la phase p, fenêtre centrée sur l'étage choisi f (décalée par t.page).
static func _tower(t: Terminal, row: Control, p: int, f: int) -> void:
	var floors: Array = FloorFacts.floors_of(p).duplicate()
	floors.reverse()
	floors.push_front(0)  # le 0, au-dessus du dernier étage
	var at := maxi(0, floors.find(f))
	var most := maxi(0, floors.size() - WINDOW)
	var start := clampi(at - WINDOW / 2 + t.page * (WINDOW - 1), 0, most)
	t.wheel = func(step: int) -> void:  # molette hors de la fiche : la tour défile
		if (step < 0 and start > 0) or (step > 0 and start < most):
			t.page += step
			t._queue(2)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.custom_minimum_size.x = BLOCK.x + 14
	row.add_child(col)
	_arrow(t, col, "up", start > 0, -1)
	var boss := []
	Economy.within(p, func(): boss.append_array(floors.filter(func(g): return g != 0 and Economy.is_boss(g))))
	boss = boss.filter(func(g): return FloorFacts.is_discovered(p, g))  # un boss ne se devine pas avant d'y être
	for i in range(start, mini(start + WINDOW, floors.size())):
		var g: int = floors[i]
		if g != 0:  # étage de maintenance au-dessus de chaque étage de mine
			var m := ColorRect.new()
			m.color = Color(0.25, 0.3, 0.42)
			m.custom_minimum_size = Vector2(BLOCK.x, MAINT * (Maintenance.BOSS_SCALE if g in boss else 1.0))
			m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			col.add_child(m)
			t.describe(m, t.tr("MAINTENANCE_FLOOR"))
		col.add_child(_block(t, p, g, g == f, g in boss))
	UiKit.spacer(col).size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arrow(t, col, "down", start < most, 1)


static func _arrow(t: Terminal, col: Control, kind: String, on: bool, step: int) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(BLOCK.x, 12)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.disabled = not on
	b.pressed.connect(func() -> void:
		t.page += step
		t._queue(2))
	var i := Icon.new(kind)
	b.add_child(i)
	i.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_child(b)


## Bloc d'un étage : son numéro ; choisi, plus clair ; boss, liseré rouge ; pas encore découvert, éteint.
static func _block(t: Terminal, p: int, g: int, chosen: bool, boss: bool) -> Button:
	var known := FloorFacts.is_discovered(p, g)
	var b := Button.new()
	b.custom_minimum_size = BLOCK
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.text = str(g)
	var base := Color(0.08, 0.2, 0.62) if known else Color(0.03, 0.06, 0.18)
	if chosen:
		base = base.lightened(0.35)
	var s := TerminalKit.box(base, BOSS_EDGE if boss else TerminalKit.EDGE)
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	b.add_theme_stylebox_override("normal", s)
	var hover: StyleBoxFlat = s.duplicate()
	hover.bg_color = base.lightened(0.2)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	if not known:
		b.add_theme_color_override("font_color", Color(0.5, 0.55, 0.7))
	b.pressed.connect(t.go.bind(["registry", "prison", "%d:%d" % [p, g]]))
	var here := p == GameState.phase and g == GameState.floor_num
	t.describe(b, (t.tr("FLOOR_N") % g).to_upper() + (" · " + t.tr("YOU_ARE_HERE") if here else ""))
	if here:
		var mark := Icon.new("right", Color(0.45, 0.95, 0.5))
		mark.size = Vector2(10, 10)
		b.add_child(mark)
		mark.position = Vector2(-12, (BLOCK.y - 10) / 2)
	if known and g != 0 and GameState.journal.news("floor:%d:%d" % [p, g]):
		NotifDot.on(b, 3.0)
	return b
