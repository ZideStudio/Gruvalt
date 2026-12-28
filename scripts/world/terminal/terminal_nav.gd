class_name TerminalNav
extends RefCounted
## Barre du haut du terminal (Terminal) : flèche de retour, puis le fil d'Ariane de la page (GRUVALT-OS › REGISTRE ›
## PÉPITES › CUIVRE), chaque niveau parent cliquable pour y remonter ; l'argent, puis le bouton rouge qui quitte le
## terminal (TerminalView), à droite, qui se remplit pendant qu'Échap est tenu. La flèche porte une pastille
## s'il reste une notification ailleurs (tout ce que la page montre est déjà vu) : elle invite à revenir en arrière.
## Barre du bas (foot) : la description de ce que vise le curseur, puis, à l'accueil, « Tout marquer comme lu ».

const FILL := Color(1, 0.6, 0.55, 0.55)  # remplissage du bouton rouge, Échap tenu


static func build(t: Terminal) -> void:
	var was := float(t.money.get_meta("roll", GameState.money)) if is_instance_valid(t.money) else GameState.money
	for c in t.bar.get_children():
		c.free()
	var back := Button.new()
	back.custom_minimum_size = Vector2(22, 18)
	back.pressed.connect(t.back)
	var arrow := Icon.new("left")
	back.add_child(arrow)
	arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.visible = not t.path.is_empty()
	t.bar.add_child(back)
	t.cue.mark("back", back)
	t.describe(back, t.tr("TERM_BACK"))
	if back.visible and not TerminalNews.pending().is_empty():
		NotifDot.on(back)
	var names := [t.tr("TERM_OS")]
	for i in t.path.size():
		names.append(label(t, i))
	if not t.tail.is_empty():
		names.append(t.tail)
	var current := names.size() - 1 if t.tail.is_empty() else names.size() - 2
	for i in names.size():
		if i > 0:
			UiKit.label(t.bar, "›", 10, TerminalKit.EDGE)
		if i < current:  # niveau parent : on y remonte
			var b := Button.new()
			b.text = names[i]
			b.flat = true
			b.add_theme_color_override("font_color", Color(0.75, 0.88, 1))
			b.add_theme_color_override("font_hover_color", Color.WHITE)
			b.pressed.connect(t.go.bind(t.path.slice(0, i)))
			t.bar.add_child(b)
		else:
			var l := Label.new()
			l.text = names[i]
			l.modulate = Color.WHITE if i == current else Color(0.75, 0.88, 1, 0.8)
			t.bar.add_child(l)
	UiKit.spacer(t.bar)
	t.money = Label.new()
	t.bar.add_child(t.money)
	Roll.to(t.money, GameState.money, UiKit.money, was)  # page refaite : il roule depuis ce qu'affichait l'ancienne
	UiKit.rich(t.bar, "{bill}", Terminal.ICON)
	var quit := Button.new()
	t.quit = quit
	quit.custom_minimum_size = Vector2(24, 18)
	quit.add_theme_stylebox_override("normal", TerminalKit.box(Color(0.45, 0.06, 0.05), Color(1, 0.45, 0.4)))
	quit.add_theme_stylebox_override("hover", TerminalKit.box(Color(0.7, 0.1, 0.08), Color(1, 0.6, 0.55)))
	quit.add_theme_stylebox_override("pressed", TerminalKit.box(Color(0.7, 0.1, 0.08), Color(1, 0.6, 0.55)))
	quit.pressed.connect(func() -> void:
		if t.view:
			t.view.leave(true))  # vue rendue au joueur, terminal éteint
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.position = Vector2(1, 1)
	fill.size = Vector2(0, quit.custom_minimum_size.y - 2)
	quit.add_child(fill)
	var door := Icon.new("exit")
	quit.add_child(door)
	door.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.bar.add_child(quit)
	t.describe(quit, t.tr("TERM_EXIT"))


## Part d'Échap tenue (0 à 1) : le bouton rouge se remplit de gauche à droite.
static func hold(t: Terminal, k: float) -> void:
	if not is_instance_valid(t.quit):
		return
	var fill: ColorRect = t.quit.get_node("Fill")
	fill.size = Vector2((t.quit.size.x - 2) * k, t.quit.size.y - 2)


## Barre du bas : après la description, « Tout marquer comme lu » à l'accueil s'il reste des nouveautés.
static func foot(t: Terminal) -> void:
	for c in t.foot.get_children():
		if c != t.desc:
			c.free()
	if not t.path.is_empty() or TerminalNews.pending().is_empty():
		return
	var ack := Button.new()  # pas plus haut que la barre : elle ne bouge pas quand il s'en va
	ack.text = " %s " % t.tr("ACK_ALL")
	ack.add_theme_font_size_override("font_size", UiKit.size(8))
	var s := TerminalKit.box(TerminalKit.BUTTON)
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	for state in ["normal", "hover", "pressed"]:
		var st: StyleBoxFlat = s.duplicate()
		if state != "normal":
			st.bg_color = TerminalKit.BUTTON.lightened(0.3)
		ack.add_theme_stylebox_override(state, st)
	ack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ack.pressed.connect(func() -> void:
		TerminalNews.ack_all()
		t.world.sfx.ui("upgrade", -14.0)
		t.refresh_alert()
		t._queue(2))
	t.foot.add_child(ack)
	t.describe(ack, t.tr("ACK_ALL_DESC"))


## Nom du niveau i du chemin.
static func label(t: Terminal, i: int) -> String:
	var id: String = t.path[i]
	match i:
		0:
			return t.tr({"upgrades": "TERM_UPGRADES", "registry": "TERM_REGISTRY", "missions": "TERM_MISSIONS",
				"guide": "TERM_GUIDE"}.get(id, id)).to_upper()
		1:
			match t.path[0]:
				"registry":
					return t.tr({"ores": "REG_ORES", "stats": "REG_STATS", "career": "REG_CAREER"}.get(id, "REG_PRISON")).to_upper()
				"guide":
					return TerminalGuide.short(t, id)
		2:
			if t.path[1] == "ores":
				return TerminalOres.name(t, id).replace("\n", " ").to_upper()
			if t.path[1] == "prison":
				return TerminalPrison.short(t, id)
			if t.path[1] == "career":
				return TerminalCareer.short(t, id)
	return id.to_upper()
