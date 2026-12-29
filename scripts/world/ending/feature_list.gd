class_name FeatureList
extends RefCounted
## Ce qui attend le joueur après la démo ou la bêta fermée : lignes à icône de l'écran de fin (EndScreen) et de l'écran
## d'accueil d'une édition plus longue (WelcomeScreen). DEMO : ce que la bêta contient déjà ; BETA : ce qui n'est que dans
## la version complète (Edition.LOCKS). Jamais le nombre de phases.

const ICON := 20.0  # icône (px)
const TILE := 24.0  # son carreau, le même à chaque ligne : elles restent alignées
const TITLE := 12
const TEXT := 10
const GAP := 12  # entre deux colonnes (px)
const STEP := 0.05  # apparition, d'une ligne à la suivante (s)
const SHOW := 0.25
## Lignes : [clé (SOON_<clé>, SOON_<clé>_TEXT), icône].
const DEMO := [["BONUS", "bonus_star"], ["TRIALS", "target"], ["DEEPER", "down"], ["LIFT", "elevator"], ["GLASSES", "glasses"],
	["ROOMBOTS", "roombot"], ["SLOT", "slot"]]
const BETA := [["TIERS", "upgrade"], ["COSMETICS", "cosmetics"], ["STATS", "stats"], ["PRESTIGE", "prestige"]]


## Ce que la version complète ajoute à l'édition m : de la démo, les deux listes.
static func after(m: String) -> Array:
	return DEMO + BETA if m == Edition.DEMO else BETA


## Ce que l'édition en cours ajoute à l'édition m : la bêta ne promet que ce qu'elle contient.
static func between(m: String) -> Array:
	return DEMO if m == Edition.DEMO and Edition.limited() else after(m)


## Lignes sur cols colonnes de largeur width, l'une après l'autre à partir de delay (s).
static func build(parent: Control, lines: Array, width: float, cols := 1, delay := 0.0) -> void:
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", GAP)
	parent.add_child(grid)
	var rows := ceili(lines.size() / float(cols))
	for c in cols:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = width
		col.add_theme_constant_override("separation", 0)
		grid.add_child(col)
		for i in range(c * rows, mini((c + 1) * rows, lines.size())):
			_line(col, lines[i], width, delay + STEP * i)


static func _line(parent: Control, line: Array, width: float, delay: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var tile := CenterContainer.new()
	tile.custom_minimum_size = Vector2.ONE * TILE
	row.add_child(tile)
	UiKit.icon(tile, line[1], int(ICON), _tint(line[1]))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", -5)  # la phrase serrée sous son titre
	row.add_child(col)
	var key: String = "SOON_" + line[0]
	var title := UiKit.label(col, _fill(parent, key), TITLE, UiKit.ACCENT)
	var text := UiKit.label(col, _fill(parent, key + "_TEXT"), TEXT, UiKit.DIM.lightened(0.25))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # trop longue pour la colonne : sur deux lignes, jamais coupée
	text.add_theme_constant_override("line_spacing", -3)  # aussi serrées entre elles que sous le titre
	for l: Label in [title, text]:
		l.custom_minimum_size.x = width - TILE - 8.0
	row.modulate.a = 0.0
	row.create_tween().tween_property(row, "modulate:a", 1.0, SHOW).set_delay(delay)


## Flèche à la couleur du jeu ; les autres icônes ont leurs couleurs.
static func _tint(kind: String) -> Color:
	return UiKit.ACCENT if kind == "down" else Color.WHITE


## Texte d'une ligne, avec ses nombres du moment (effets des bonus, épreuves absentes de la démo).
static func _fill(node: Node, key: String) -> String:
	match key:
		"SOON_BONUS_TEXT":
			return node.tr(key) % Bonuses.IDS.size()
		"SOON_TRIALS":
			return node.tr(key) % (Economy.drawn_trials().size() - Economy.drawn_trials(1).size())
	return node.tr(key)
