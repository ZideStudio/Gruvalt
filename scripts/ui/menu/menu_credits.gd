class_name MenuCredits
extends RefCounted
## Page Crédits du menu (PauseMenu), autrefois l'onglet « À propos » des paramètres : le jeu, le studio, la version,
## puis ce qu'il doit à d'autres (moteur, multijoueur, polices) et leurs licences. « Retour » en bas à gauche.


static func build(m: PauseMenu, parent: Control) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	parent.add_child(column)
	UiKit.title(column, m.tr("CREDITS"), 26)
	column.add_child(PauseMenu._push())
	var version: String = ProjectSettings.get_setting("application/config/version", "0.1")
	for part in [["GRUVALT", 36, UiKit.ACCENT],
			[m.tr(Edition.label()) if Edition.limited() else "", MenuSettings.FONT, UiKit.ACCENT],
			[m.tr("GAME_BY") % "Zide Studio", MenuSettings.FONT, UiKit.TEXT], [m.tr("VERSION") % version, MenuSettings.SMALL, UiKit.DIM],
			["", MenuSettings.SMALL, UiKit.DIM],
			[m.tr("MADE_WITH_GODOT") % Engine.get_version_info().string, MenuSettings.SMALL, UiKit.DIM],
			[m.tr("CREDITS_STEAM"), MenuSettings.SMALL, UiKit.DIM], [m.tr("CREDITS_FONTS"), MenuSettings.SMALL, UiKit.DIM]]:
		var l := UiKit.logo(column, part[0], part[1]) if part[0] == "GRUVALT" else UiKit.label(column, part[0], part[1], part[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(PauseMenu._push())
	PauseMenu.item(column, m.tr("BACK"), m._go.bind("menu"), MenuSettings.TAB, true)  # en bas à gauche, comme partout
