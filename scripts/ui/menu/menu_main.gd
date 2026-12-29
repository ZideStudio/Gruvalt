class_name MenuMain
extends RefCounted
## Accueil du menu (PauseMenu) : le logo, puis trois groupes espacés (jouer et sauvegardes ; multijoueur ; paramètres
## et crédits) et, tout en bas, à l'écart, « Sauvegarder et quitter », qu'il faut casser en QUIT_HITS coups.
## Le logo (LOGO_HITS coups) et la ligne dessous (TAGLINE_HITS) se cassent aussi, pour le plaisir.

const GROUP_GAP := 14.0  ## écart entre deux groupes d'entrées
const QUIT_HITS := 5
const LOGO_HITS := 5
const TAGLINE_HITS := 2
const PLAY := Color(1.0, 0.84, 0.42)  # doré
const PLAY_HOVER := Color(1.0, 0.93, 0.66)
const PLAY_SHADOW := Color(0.72, 0.46, 0.08, 0.9)
const QUIT := Color(0.95, 0.6, 0.56)  # légèrement rouge
const QUIT_HOVER := Color(1.0, 0.4, 0.34)


static func build(m: PauseMenu, parent: Control) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	parent.add_child(column)
	column.add_child(PauseMenu._push())
	_breakable(m, UiKit.logo(column, "GRUVALT", 52), LOGO_HITS)
	_breakable(m, UiKit.label(column, (m.tr(Edition.label()) + "  ·  " if Edition.limited() else "") + "Zide Studio", 13, UiKit.DIM), TAGLINE_HITS)
	column.add_child(PauseMenu._gap(18))
	PauseMenu._shadow(PauseMenu._tint(PauseMenu.item(column, m.tr("PLAY"), m.close, 22, true), PLAY, PLAY_HOVER), PLAY_SHADOW, 22)
	PauseMenu.item(column, m.tr("SAVES"), m._go_saves, 22, true)
	column.add_child(PauseMenu._gap(GROUP_GAP))
	var players := Net.members().size() if Net.social() else 0  # seul dans sa partie hébergée : rien à dire
	var group := m.tr("MULTIPLAYER") + ("  ·  " + m.tr("NET_PLAYERS_SHORT") % players if players > 0 else "")
	PauseMenu.item(column, group, m._go.bind("group"), 22, true)
	column.add_child(PauseMenu._gap(GROUP_GAP))
	PauseMenu.item(column, m.tr("SETTINGS"), m._go.bind("settings"), 22, true)
	PauseMenu.item(column, m.tr("CREDITS"), m._go.bind("credits"), 22, true)
	column.add_child(PauseMenu._push())
	var quit := PauseMenu._tint(PauseMenu.item(column, m.tr("SAVE_AND_QUIT"), _quit.bind(m), 22, true), QUIT, QUIT_HOVER)
	quit.set_meta("break_hits", QUIT_HITS)


## Texte cassable sans action ; sa zone s'arrête au texte (éclats et secousse sur lui seul).
static func _breakable(m: PauseMenu, l: Label, hits: int) -> void:
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.set_meta("break_hits", hits)
	BreakItem.attach(l, Callable(), m)


static func _quit(m: PauseMenu) -> void:
	GameState.save_game()
	m.get_tree().quit()
