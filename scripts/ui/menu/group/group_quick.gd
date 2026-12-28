class_name GroupQuick
extends RefCounted
## Bas de la page Multijoueur (MenuGroup) : Retour à gauche (cassable, comme partout), puis les réglages rapides, une
## infobulle chacun : multijoueur automatique, hologrammes des autres, partie ouverte à nos amis (chaque membre pour
## les siens, Net.set_open ; seul, pour la prochaine partie).


static func build(m: PauseMenu, page: VBoxContainer) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	page.add_child(bar)
	PauseMenu.item(bar, m.tr("BACK"), m._go.bind("menu"), MenuSettings.TAB, true)
	UiKit.spacer(bar)
	_toggle(m, bar, "AUTO_MULTIPLAYER", Settings.get_value("auto_multiplayer"), "AUTO_MULTIPLAYER_HELP",
		func() -> void: Settings.set_value("auto_multiplayer", not Settings.get_value("auto_multiplayer")))
	_toggle(m, bar, "HOLOGRAMS", Settings.get_value("holograms"), "NET_TIP_HOLOGRAMS",
		func() -> void: Settings.set_value("holograms", not Settings.get_value("holograms")))
	var open: bool = Settings.get_value("friends_open")
	_toggle(m, bar, "NET_OPEN_SHORT", open, "NET_TIP_OPEN", func() -> void: Net.set_open(not open))


## Intitulé estompé, puis Oui/Non (orange : actif) ; l'un comme l'autre bascule le réglage, et s'éclairent ensemble
## au survol ; l'infobulle tient sur les deux.
static func _toggle(m: PauseMenu, bar: HBoxContainer, title: String, on: bool, tip: String, fn: Callable) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	bar.add_child(box)
	var l := MenuGroup.cmd(box, m.tr(title), fn)
	var b := MenuGroup.cmd(box, m.tr("NET_YES" if on else "NET_NO"), fn)
	var paint := func(hot: bool) -> void:
		l.add_theme_color_override("font_color", UiKit.ACCENT if hot else UiKit.DIM)
		b.add_theme_color_override("font_color", UiKit.ACCENT if hot or on else UiKit.DIM)
	for c: Button in [l, b]:
		MenuTip.attach(m, c, func() -> String: return m.tr(tip))
		c.mouse_entered.connect(paint.bind(true))
		c.mouse_exited.connect(paint.bind(false))
	paint.call(false)
