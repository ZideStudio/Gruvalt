class_name TerminalRow
extends RefCounted
## Ligne d'achat du terminal (Terminal) : picto, nom et jauge de niveau, effet (valeur actuelle → suivante), puis le
## prix (bouton) ou « MAX ». La ligne entière porte sa description, affichée en bas de l'écran quand on la vise : pas
## de petite cible à viser. Juste achetée, elle s'illumine et sa nouvelle case de jauge clignote.

const PIP := Vector2(6, 3)
const FILL := Color(0.55, 0.85, 1.0)
const EMPTY := Color(1, 1, 1, 0.15)
const CAP := Color(0.85, 0.16, 0.12)  # cran d'un niveau de la phase qu'un étage plus loin débloquera (caps)
const PRICE_W := 64.0  # largeur minimale de la colonne des prix (et de « MAX »)


## key : clé du picto (TerminalTabs.PICTOS) et de l'illumination après achat ; top : niveau maximal de la phase en
## cours (rien des suivantes), 0 pour un déblocage (sans jauge) ; reach : niveaux achetables pour l'instant (au-delà,
## crans rouges : un étage plus loin les débloquera ; -1 : tous) ; price : parts du prix (TerminalTabs.cost). Sans fn, la ligne est au maximum (locked : retenue par l'étage
## atteint, « VERROUILLÉ » au lieu de « MAX »).
static func add(t: Terminal, key: String, title: String, lvl: int, top: int, fx: String, desc: String,
		price := [], fn := Callable(), can := Callable(), locked := false, badge := "", reach := -1) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 24
	t.body.add_child(row)
	t.describe(row, desc)
	var pic := UiKit.icon(row, TerminalTabs.PICTOS.get(key, "gear"), 18)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 1)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	var l := Label.new()
	l.text = title
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS  # cède la place à l'effet et au prix
	left.add_child(l)
	var fresh: ColorRect  # case gagnée par l'achat
	if top > 1:
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 1)
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left.add_child(pips)
		for k in top:
			var p := _pip(pips, FILL if k < lvl else EMPTY if reach < 0 or k < reach else CAP)
			if k == lvl - 1:
				fresh = p
	if not fx.is_empty():
		row.set_meta("fx", UiKit.rich(row, fx, Terminal.ICON))
	row.set_meta("price", TerminalKit.button(t, price, fn, can, row) if fn.is_valid() else _max_badge(t, row, locked, badge))
	t.cue.mark("buy:" + key, row.get_meta("price"))
	if TerminalUpgrades.row_news(key):  # plafond relevé : pastille jusqu'à la sortie du survol (Terminal) ou au clic
		row.set_meta("on_leave", TerminalUpgrades.seen.bind(t, key, NotifDot.on(pic)))
	if key == t.flash:
		_light(row, fresh)


## Cran de jauge ; rouge (un étage plus loin), il garde un liseré pour se voir sur le fond.
static func _pip(parent: Control, c: Color) -> ColorRect:
	var p := ColorRect.new()
	p.custom_minimum_size = PIP
	p.color = EMPTY if c == CAP else c
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	if c == CAP:
		var core := ColorRect.new()
		core.color = CAP
		core.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(core)
		core.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 1)
	return p


## Amélioration pas encore accessible : picto en silhouette, nom brouillé, jauge de la phase en crans vides, sans prix.
static func hidden(t: Terminal, key: String, title: String, top: int, desc: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 24
	t.body.add_child(row)
	t.describe(row, desc)
	var pic := UiKit.icon(row, TerminalTabs.PICTOS.get(key, "gear"), 18)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pic.modulate = Color(0, 0, 0, 0.9)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 3)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	Scramble.make(left, title, 13).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # sinon étiré sur toute la ligne
	if top > 1:
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 1)
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left.add_child(pips)
		for k in top:
			_pip(pips, EMPTY)


## Colonnes de l'onglet alignées d'une ligne à l'autre : effets de la largeur du plus long (alignés à gauche), prix et
## « MAX » de celle du plus large.
static func align(t: Terminal) -> void:
	var widths := {"fx": 0.0, "price": PRICE_W}
	for row in t.body.get_children():
		for col in widths:
			if row.has_meta(col):
				widths[col] = maxf(widths[col], row.get_meta(col).get_combined_minimum_size().x)
	for row in t.body.get_children():
		for col in widths:
			if row.has_meta(col):
				row.get_meta(col).custom_minimum_size.x = widths[col]


## Amélioration interrupteur au maximum (« toggle ») : son « MAX » devient un bouton « ACTIVÉ » (vert) ou
## « DÉSACTIVÉ » (rouge) qui coupe ou rend son effet (GameState.switched_off).
static func switch(t: Terminal, id: String) -> void:
	var row: HBoxContainer = t.body.get_child(t.body.get_child_count() - 1)
	var old: Control = row.get_meta("price")
	var on := GameState.enabled(id)
	var b := Button.new()
	b.text = t.tr("SWITCH_ON" if on else "SWITCH_OFF")
	b.custom_minimum_size.x = PRICE_W
	for k in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		var lit := 1.25 if k == "hover" else 1.0
		s.bg_color = (Color(0.08, 0.4, 0.2) if on else Color(0.5, 0.08, 0.06)) * lit
		s.border_color = Color(0.5, 1, 0.6) if on else Color(1, 0.45, 0.4)
		s.set_border_width_all(1)
		s.set_corner_radius_all(3)
		b.add_theme_stylebox_override(k, s)
	b.pressed.connect(func() -> void:
		if on:
			GameState.switched_off.append(id)
		else:
			GameState.switched_off.erase(id)
		t._queue(2))
	row.add_child(b)
	row.move_child(b, old.get_index())
	old.free()
	row.set_meta("price", b)


## « MAX », cadenas (locked), ou le texte badge (clé) dans le cadre du cadenas.
static func _max_badge(t: Terminal, row: HBoxContainer, locked := false, badge := "") -> Label:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.3, 0.22, 0.06) if locked else Color(0.08, 0.4, 0.2)
	s.border_color = Color(1, 0.8, 0.4) if locked else Color(0.5, 1, 0.6)
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	var m := Label.new()
	m.text = t.tr(badge if not badge.is_empty() else "CAPPED" if locked else "MAXED")
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	m.custom_minimum_size.x = PRICE_W
	m.add_theme_stylebox_override("normal", s)
	row.add_child(m)
	return m


## Juste achetée : la ligne s'illumine puis s'éteint, la nouvelle case clignote. Tweens portés par la ligne et la
## case : ils meurent avec elles si l'onglet se reconstruit entre-temps.
static func _light(row: Control, pip: ColorRect) -> void:
	row.modulate = Color(1.8, 1.8, 1.8)
	row.create_tween().tween_property(row, "modulate", Color.WHITE, 0.6)
	if pip:
		var blink := pip.create_tween().set_loops(3)
		blink.tween_property(pip, "color", Color.WHITE, 0.08)
		blink.tween_property(pip, "color", FILL, 0.12)
