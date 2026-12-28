class_name GroupQuick
extends RefCounted
## Bas de la page Multijoueur (MenuGroup) : Retour à gauche (cassable, comme partout), puis les réglages rapides, une
## infobulle chacun : multijoueur automatique, hologrammes des autres, partie ouverte aux amis (l'hôte la change en
## direct ; seul, elle vaut pour la prochaine partie hébergée ; un membre ne peut pas la changer).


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
	if Net.in_group():
		var open := Net.is_open()
		var b := _toggle(m, bar, "NET_OPEN_SHORT", open, "NET_TIP_OPEN" if Net.host() else "NET_TIP_HOST_ONLY",
			func() -> void: Net.set_open(not open))
		b.disabled = not Net.host()
	else:
		_toggle(m, bar, "NET_OPEN_SHORT", Settings.get_value("host_open"), "NET_TIP_OPEN_NEXT",
			func() -> void: Settings.set_value("host_open", not Settings.get_value("host_open")))


## Intitulé estompé, puis Oui/Non cliquable (orange : actif) ; l'infobulle tient sur les deux.
static func _toggle(m: PauseMenu, bar: HBoxContainer, title: String, on: bool, tip: String, fn: Callable) -> Button:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	bar.add_child(box)
	var l := UiKit.label(box, m.tr(title), MenuGroup.TEXT, UiKit.DIM)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	var b := MenuGroup.cmd(box, m.tr("NET_YES" if on else "NET_NO"), fn)
	b.add_theme_color_override("font_color", UiKit.ACCENT if on else UiKit.DIM)
	MenuTip.attach(m, b, func() -> String: return m.tr(tip))
	MenuTip.attach(m, l, func() -> String: return m.tr(tip))
	return b
