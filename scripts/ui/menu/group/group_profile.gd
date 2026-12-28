class_name GroupProfile
extends RefCounted
## Haut de la page Multijoueur (MenuGroup) : notre avatar et notre pseudo (hors Steam : n° de prisonnier), notre
## couleur d'hologramme en cours (grand carré) et nos favorites, dans l'ordre (NetColors). Un clic sur l'une ouvre la
## palette (NetColors.COUNT couleurs) par-dessus la page : celles tenues par un autre membre sont barrées (infobulle :
## qui la tient), on peut quand même les choisir (prises dès qu'elles se libèrent) ; une favorite après la première
## peut être retirée.

const BIG := 22  ## carré de la couleur en cours
const SLOT := 15  ## carré d'une favorite
const CELL := 14  ## carré de la palette


static func build(m: PauseMenu, page: VBoxContainer) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	page.add_child(bar)
	var name := Net.my_name()
	if name.is_empty():
		name = m.tr("PRISONER_NUMBER") % GameState.prisoner
	NetAvatars.make(bar, Net.me(), name, 26, NetColors.of(Net.me()))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", -2)
	bar.add_child(col)
	var title := UiKit.title(col, name, 16, UiKit.TEXT)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var favs := NetColors.mine()
	var now := NetColors.index_of(Net.me())
	var holder: int = NetColors.holders().get(favs[0], 0) if not favs.is_empty() else 0
	if Net.in_group() and holder != 0 and holder != Net.me():
		UiKit.label(col, m.tr("NET_COLOR_TAKEN") % Net.name_of(holder), MenuGroup.SMALL, UiKit.ACCENT)
	else:
		UiKit.label(col, m.tr("MULTIPLAYER"), MenuGroup.SMALL, UiKit.DIM)
	UiKit.label(bar, m.tr("NET_COLOR"), MenuGroup.TEXT, UiKit.DIM)
	var big := Swatch.make(bar, now, BIG)
	big.pressed.connect(_pick.bind(m, 0))
	MenuTip.attach(m, big, func() -> String: return m.tr("NET_COLOR_TIP"))
	bar.add_child(PauseMenu._gap(0))
	UiKit.label(bar, m.tr("NET_FAVORITES"), MenuGroup.TEXT, UiKit.DIM)
	for i in HoloPalette.FAVORITES:
		var s := Swatch.make(bar, favs[i] if i < favs.size() else -1, SLOT)
		s.number = i + 1
		s.lit = i == MenuGroup.palette
		s.pressed.connect(_pick.bind(m, i))
		s.name = "Favorite%d" % i
		MenuTip.attach(m, s, func() -> String: return m.tr("NET_FAVORITE_N") % (i + 1))


## Ouvre la palette de la favorite slot (une seule favorite de plus à la fois : la suivante de la liste).
static func _pick(m: PauseMenu, slot: int) -> void:
	MenuGroup.palette = mini(slot, NetColors.mine().size())
	m._go("group")


## Palette sous la case de la favorite slot (la page vient d'être bâtie : sa place est connue).
static func open_palette(m: PauseMenu, slot: int) -> void:
	var anchor := m.top().find_child("Favorite%d" % slot, true, false) as Control
	if anchor == null:
		MenuGroup.palette = -1
		return
	var close := func() -> void:
		MenuGroup.palette = -1
		m._go("group")
	var catcher := Control.new()
	m.top().add_child(catcher)
	catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catcher.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close.call())
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuTheme.panel(MenuTheme.EDGE, 1, 6))
	m.top().add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	UiKit.label(head, m.tr("NET_FAVORITE_N") % (slot + 1), MenuGroup.TEXT, UiKit.ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var favs := NetColors.mine()
	if slot > 0 and slot < favs.size():
		MenuGroup.cmd(head, m.tr("NET_REMOVE"), func() -> void:
			MenuGroup.palette = -1
			NetColors.set_mine(slot, -1))
	var grid := GridContainer.new()
	grid.columns = 10
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	col.add_child(grid)
	var held := NetColors.holders()
	for c in HoloPalette.COUNT:
		var s := Swatch.make(grid, c, CELL)
		var who: int = held.get(c, 0)
		s.taken = who != 0 and who != Net.me()
		s.lit = slot < favs.size() and favs[slot] == c
		s.number = favs.find(c) + 1
		s.pressed.connect(func() -> void:
			MenuGroup.palette = -1
			NetColors.set_mine(slot, c))
		if s.taken:
			MenuTip.attach(m, s, func() -> String: return m.tr("NET_TIP_TAKEN") % Net.name_of(who))
	panel.size = panel.get_combined_minimum_size()
	var r := anchor.get_global_rect()
	panel.position = Vector2(clampf(r.end.x - panel.size.x, 4, m.top().size.x - panel.size.x - 4), r.end.y + 4)
	m.dismiss = close
	m.wire(panel)


## Case de couleur cliquable, à angles vifs, cernée de noir : orange quand elle est choisie (lit), barrée quand un
## autre la tient (taken), son n° de favorite dans le coin (number), « + » quand elle est vide (indice -1).
class Swatch extends Button:
	var index := -1
	var number := 0
	var lit := false
	var taken := false

	static func make(parent: Control, i: int, px: int) -> Swatch:
		var s := Swatch.new()
		s.index = i
		s.custom_minimum_size = Vector2(px, px)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.focus_mode = Control.FOCUS_NONE
		s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		s.set_meta("no_zoom", true)
		parent.add_child(s)
		s.mouse_entered.connect(s.queue_redraw)
		s.mouse_exited.connect(s.queue_redraw)
		return s

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color.BLACK)
		var inner := r.grow(-1)
		if index < 0:
			draw_rect(inner, Color(1, 1, 1, 0.06))
			var c := (size / 2).floor()
			draw_rect(Rect2(c - Vector2(3, 0), Vector2(7, 1)), UiKit.DIM)
			draw_rect(Rect2(c - Vector2(0, 3), Vector2(1, 7)), UiKit.DIM)
		else:
			draw_rect(inner, NetColors.color(index))
			draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1)), Color(1, 1, 1, 0.3))  # reflet
		if taken:
			draw_rect(inner, Color(0, 0, 0, 0.45))
			for k in int(inner.size.x):
				draw_rect(Rect2(inner.position + Vector2(k, k), Vector2.ONE), Color(0, 0, 0, 0.9))
		if number > 0 and size.x >= 14:
			draw_string(UiKit.TEXT_FONT, Vector2(2, size.y - 2), str(number), HORIZONTAL_ALIGNMENT_LEFT, -1,
				9, Color.WHITE)
		if lit or is_hovered():
			draw_rect(r, UiKit.ACCENT if lit else Color(1, 1, 1, 0.8), false, 1.0)
