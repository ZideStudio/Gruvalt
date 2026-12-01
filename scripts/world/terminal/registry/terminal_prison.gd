class_name TerminalPrison
extends RefCounted
## Registre › Prison (Terminal), phase en cours seulement, en deux onglets. Étages : à gauche, la tour de la prison,
## du 0 en haut au plus profond en bas, chaque étage surmonté de son étage de maintenance (deux fois plus haut
## au-dessus d'un boss découvert), qui défile (l'étage choisi centré à l'ouverture, la position gardée ensuite) ; à droite, la fiche de l'étage choisi (par défaut
## celui où l'on est) : grille, minerais, épreuves, boss, prix, déblocages, nos chiffres. Pas encore découvert :
## « informations non récoltées », boss compris. Général : nos totaux de toute la partie (Journal).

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
			t.scrolls.erase("tower")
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


## Tour de la phase p, qui défile ; l'étage choisi f centré à l'ouverture.
static func _tower(t: Terminal, row: Control, p: int, f: int) -> void:
	var floors: Array = FloorFacts.floors_of(p).duplicate()
	floors.reverse()
	floors.push_front(0)  # le 0, au-dessus du dernier étage
	var col := TerminalKit.scroller(row)
	var sc := col.get_parent() as ScrollContainer
	sc.size_flags_horizontal = Control.SIZE_FILL
	sc.custom_minimum_size.x = BLOCK.x + 32  # la flèche « vous êtes ici » et la barre de défilement comprises
	var chosen: Control
	var boss := []
	Economy.within(p, func(): boss.append_array(floors.filter(func(g): return g != 0 and Economy.is_boss(g))))
	boss = boss.filter(func(g): return FloorFacts.is_discovered(p, g))  # un boss ne se devine pas avant d'y être
	for g in floors:
		if g != 0:  # étage de maintenance au-dessus de chaque étage de mine
			var m := ColorRect.new()
			m.color = Color(0.25, 0.3, 0.42)
			m.custom_minimum_size = Vector2(BLOCK.x, MAINT * (Maintenance.BOSS_SCALE if g in boss else 1.0))
			m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			col.add_child(m)
			t.describe(m, t.tr("MAINTENANCE_FLOOR"))
		var b := _block(t, p, g, g == f, g in boss)
		col.add_child(b)
		if g == f:
			chosen = b
	TerminalKit.keep(t, col, "tower", chosen)


## Bloc d'un étage : son numéro ; choisi, plus clair ; boss, liseré rouge ; pas encore découvert, éteint.
static func _block(t: Terminal, p: int, g: int, chosen: bool, boss: bool) -> Button:
	var known := FloorFacts.is_discovered(p, g)
	var b := Button.new()
	b.custom_minimum_size = BLOCK
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.text = str(g)
	var base := TerminalKit.BUTTON if known else Color(0.03, 0.06, 0.18)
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
	b.pressed.connect(func() -> void:  # la tour reste où elle est
		var at = t.scrolls.get("tower")
		t.go(["registry", "prison", "%d:%d" % [p, g]])
		if at != null:
			t.scrolls["tower"] = at)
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
