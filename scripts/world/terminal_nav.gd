class_name TerminalNav
extends RefCounted
## Barre du haut du terminal (Terminal) : flèche de retour, puis le fil d'Ariane de la page (GRUVALT-OS › REGISTRE ›
## PÉPITES › CUIVRE), chaque niveau parent cliquable pour y remonter ; l'argent, puis le bouton rouge qui quitte le
## terminal (TerminalView), à droite. La flèche porte une pastille
## s'il reste une notification ailleurs (tout ce que la page montre est déjà vu) : elle invite à revenir en arrière.

const SEP := Color(0.6, 0.8, 1, 0.5)


static func build(t: Terminal) -> void:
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
			UiKit.label(t.bar, "›", 10, SEP)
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
	t.money.text = UiKit.money(GameState.money)
	t.bar.add_child(t.money)
	UiKit.rich(t.bar, "{bill}", Terminal.ICON)
	var quit := Button.new()
	quit.custom_minimum_size = Vector2(24, 18)
	quit.add_theme_stylebox_override("normal", TerminalKit.box(Color(0.45, 0.06, 0.05), Color(1, 0.45, 0.4)))
	quit.add_theme_stylebox_override("hover", TerminalKit.box(Color(0.7, 0.1, 0.08), Color(1, 0.6, 0.55)))
	quit.add_theme_stylebox_override("pressed", TerminalKit.box(Color(0.7, 0.1, 0.08), Color(1, 0.6, 0.55)))
	quit.pressed.connect(func() -> void:
		if t.view:
			t.view.leave(true))  # vue rendue au joueur, terminal éteint
	var door := Icon.new("exit")
	quit.add_child(door)
	door.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.bar.add_child(quit)
	t.describe(quit, t.tr("TERM_EXIT"))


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
					return t.tr("REG_ORES" if id == "ores" else "REG_PRISON").to_upper()
				"guide":
					return TerminalGuide.short(t, id)
		2:
			if t.path[1] == "ores":
				return TerminalOres.name(t, id).replace("\n", " ").to_upper()
			if t.path[1] == "prison":
				return TerminalPrison.short(t, id)
	return id.to_upper()
