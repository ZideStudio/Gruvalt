class_name GroupGames
extends RefCounted
## Sous les joueurs de la carte « Partie » (GroupMembers) : les autres parties ouvertes à leurs amis de nos amis
## (NetGames : le plus de favoris d'abord, puis le plus de joueurs), à rejoindre d'un clic (on quitte la nôtre). Une
## ligne : avatar et pseudo de l'ami (son hôte s'il l'est), joueurs / places, « Rejoindre ». Au survol du nombre, ses
## joueurs (avatar et pseudo, un par ligne ; la molette les fait défiler). La moitié de la carte au plus, puis la
## liste défile.

const ROSTER_W := 130.0  ## largeur de l'infobulle des joueurs
const ROSTER_H := 150.0  ## au-delà, elle défile
const LINE := 18.0


static func build(m: PauseMenu, c: VBoxContainer) -> void:
	var games := Net.open_games()
	if games.is_empty():
		return
	UiKit.rule(c)
	MenuGroup.text(c, m.tr("NET_OTHER_GAMES"), UiKit.DIM, MenuGroup.SMALL)
	var rows := MenuGroup.list(m, c, "games")
	var s := rows.get_parent().get_parent() as ScrollContainer
	s.size_flags_vertical = Control.SIZE_FILL
	var fit := func() -> void:  # sa hauteur, sans dépasser la moitié de la carte
		s.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, c.size.y * 0.5)
	c.resized.connect(fit)
	rows.minimum_size_changed.connect(fit)
	for g in games:
		var r := MenuGroup.row(rows)
		var name := Net.name_of(g[0])
		NetAvatars.make(r, g[0], name, 16)
		MenuGroup.name_block(r, name, "")
		_count(m, r, g[1], g[2])
		PauseMenu._tint(MenuGroup.cmd(r, m.tr("NET_JOIN"), GroupMembers.ask.bind(m, "switch", g[1])), MenuMain.PLAY, MenuMain.PLAY_HOVER)


## « 3/30 » : au survol, la liste de ses joueurs ; la molette y défile (la liste des parties, elle, ne bouge pas).
static func _count(m: PauseMenu, r: Control, game: int, players: int) -> void:
	var l := UiKit.label(r, "%s/%d" % [str(players) if players else "?", Seating.MAX], MenuGroup.SMALL, UiKit.DIM)
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.mouse_default_cursor_shape = Control.CURSOR_HELP
	MenuTip.attach_node(m, l, _roster.bind(m, game))
	l.gui_input.connect(func(e: InputEvent) -> void:
		var b := e as InputEventMouseButton
		if b == null or not b.pressed or b.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return
		l.accept_event()
		var tip = l.get_meta("tip") if l.has_meta("tip") else null
		if is_instance_valid(tip):
			for sc in tip.find_children("*", "ScrollContainer", true, false):
				sc.scroll_vertical += int(LINE) * (-1 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 1))


## Joueurs d'une partie où l'on n'est pas, dans l'ordre d'arrivée (Steam les donne à la demande : d'abord rien).
static func _roster(m: PauseMenu, game: int) -> Control:
	var ids := NetGames.players_of(Net, game)
	if ids.is_empty():
		var wait := Label.new()
		wait.text = m.tr("NET_ROSTER_WAIT")
		wait.add_theme_font_size_override("font_size", UiKit.size(MenuTip.FONT))
		wait.add_theme_color_override("font_color", UiKit.DIM)
		return wait
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # la molette suffit
	s.custom_minimum_size = Vector2(ROSTER_W, minf(ids.size() * (LINE + 2.0), ROSTER_H))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	s.add_child(col)
	for id in ids:
		var r := HBoxContainer.new()
		r.custom_minimum_size.y = LINE
		r.add_theme_constant_override("separation", 5)
		col.add_child(r)
		var name := Net.name_of(id)
		NetAvatars.make(r, id, name, 14)
		var l := UiKit.label(r, name, MenuTip.FONT, UiKit.TEXT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return s
