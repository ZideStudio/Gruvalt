class_name GroupModes
extends RefCounted
## Modes de jeu de la page Multijoueur (MenuGroup). Seul : le bloc du mode histoire en tête de « Héberger une partie »
## (GroupLobby) ; en partie : une colonne entre la partie et ses joueurs avec les trois modes. Fonds : vues du jeu
## figées (ModeShots). Seul le mode histoire existe (« ACTUEL », « PAR DÉFAUT ») ; les autres sont « À VENIR »,
## voilés. Rien à cliquer pour l'instant : au survol, une infobulle le dit (déjà choisi, à venir ; pour un membre,
## seul l'hôte choisit). Affichage seul : ni sauvegarde ni réseau.

const WIDTH := 110.0  ## colonne des modes
const HOST_H := 64.0  ## bloc de la carte Héberger
const MODES := ["story", "race", "tournament"]
const LIVE := "story"  ## seul mode jouable pour l'instant
const NAMES := {"story": "MODE_STORY", "race": "MODE_RACE", "tournament": "MODE_TOURNAMENT"}
const EDGE := Color(1, 1, 1, 0.14)
const EDGE_HOVER := Color(1, 1, 1, 0.3)
const TAG_INK := Color(0.08, 0.08, 0.09)
const TAG_DEFAULT := Color(0.78, 0.79, 0.8)
const TAG_SOON := Color(0.6, 0.61, 0.64)


static func column(m: PauseMenu, body: HBoxContainer) -> void:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = WIDTH
	col.add_theme_constant_override("separation", 6)
	body.add_child(col)
	for mode in MODES:
		block(m, col, mode).size_flags_vertical = Control.SIZE_EXPAND_FILL


## Bloc d'un mode : vue du jeu en fond (ModeShots), titre en bas à gauche, étiquettes en haut à droite. Désactivé
## (rien à choisir encore), il s'éclaire pourtant au survol, le temps de son infobulle.
static func block(m: PauseMenu, parent: Control, mode: String) -> Button:
	var live := mode == LIVE
	var b := PauseMenu.item(parent, "", Callable(), MenuGroup.TEXT)
	b.set_meta("no_zoom", true)
	b.disabled = true
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW
	b.clip_contents = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edge := UiKit.ACCENT if live else EDGE  # le mode choisi garde son cadre éclairé
	var box := UiKit.flat(Color(0, 0, 0, 0.4), 0, edge)
	box.set_border_width_all(1)
	b.add_theme_stylebox_override("disabled", box)
	var lit := UiKit.ACCENT.lightened(0.35) if live else EDGE_HOVER
	b.mouse_entered.connect(func() -> void: box.border_color = lit)
	b.mouse_exited.connect(func() -> void: box.border_color = edge)
	var shot := ModeShots.make(m.world, mode)
	if shot:
		_inset(b, shot)
	if not live:  # à venir : voilé, presque éteint (rien à choisir)
		var veil := ColorRect.new()
		veil.color = Color(0.03, 0.03, 0.04, 0.74)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_inset(b, veil)
	var title := UiKit.label(b, m.tr(NAMES[mode]).to_upper(), MenuGroup.TITLE, UiKit.TEXT if live else UiKit.DIM)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	var tags := VBoxContainer.new()
	tags.add_theme_constant_override("separation", 2)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(tags)
	if live:
		_tag(tags, m.tr("MODE_CURRENT"), UiKit.ACCENT)
		_tag(tags, m.tr("MODE_DEFAULT"), TAG_DEFAULT)
	else:
		_tag(tags, m.tr("MODE_SOON"), TAG_SOON)
	tags.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 3)
	tags.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var tip := "MODE_LATER" if not live else ("MODE_ALREADY" if not Net.in_group() or Net.host() else "MODE_HOST_ONLY")
	MenuTip.attach(m, b, func() -> String: return m.tr(tip))
	return b


## Enfant c qui remplit b, son cadre de 1 px restant visible.
static func _inset(b: Control, c: Control) -> void:
	b.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 1)


## Pastille de couleur, texte sombre sans le contour noir du thème du menu.
static func _tag(parent: Control, text: String, bg: Color) -> void:
	var p := PanelContainer.new()
	var box := UiKit.flat(bg, 0)
	box.set_content_margin_all(0)
	box.content_margin_left = 3
	box.content_margin_right = 3
	p.add_theme_stylebox_override("panel", box)
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var l := UiKit.label(p, text, MenuGroup.SMALL, TAG_INK)
	l.add_theme_constant_override("outline_size", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
