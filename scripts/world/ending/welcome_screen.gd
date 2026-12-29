class_name WelcomeScreen
extends RefCounted
## Écran d'accueil d'une édition plus longue que la dernière jouée (GameState.upgraded : de la démo ou de la bêta fermée au
## jeu complet, de la démo à la bêta) : page du menu (PauseMenu) montrée une seule fois, à la fin du chargement. Le merci,
## ce que cette édition ajoute (FeatureList, sur deux colonnes) et, tout en bas, « Continuer » (aussi sur Échap), qui
## reprend la dernière partie jouée, finie ou non.

const PAGE := "welcome"
const LIST := 286.0  # largeur d'une colonne (px)
const PER_COL := 6  # au-delà, seconde colonne

static var preview := ""  # console (`mode welcome`) : édition d'où l'on ferait semblant de venir


## Première page du menu au lancement.
static func first() -> String:
	return PAGE if not GameState.upgraded.is_empty() else "menu"


## Montré par la console, ou après un changement d'édition en jeu ; le menu a pu rester ouvert.
static func open(w: MineFloor, from := "") -> void:
	preview = from
	if w.menu.is_open:
		w.menu._go(PAGE)
	else:
		w.menu.open(true, PAGE)


static func build(m: PauseMenu, parent: Control) -> void:
	var from := preview if not preview.is_empty() else GameState.upgraded
	var lines := FeatureList.between(from)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	parent.add_child(col)
	UiKit.title(col, m.tr("WELCOME_BETA" if Edition.limited() else "WELCOME_THANKS"), 26)
	UiKit.label(col, m.tr("WELCOME_NEWS"), 15, UiKit.TEXT)
	col.add_child(PauseMenu._push())
	var cols := 1 if lines.size() <= PER_COL else 2
	FeatureList.build(col, lines, LIST * (3 - cols), cols, 0.3)  # seule, la colonne prend toute la largeur
	col.add_child(PauseMenu._push())
	var b := PauseMenu.item(col, m.tr("CONTINUE"), _continue.bind(m), 22, true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	PauseMenu._shadow(PauseMenu._tint(b, MenuMain.PLAY, MenuMain.PLAY_HOVER), MenuMain.PLAY_SHADOW, 22)
	m.dismiss = _continue.bind(m)


static func _continue(m: PauseMenu) -> void:
	preview = ""
	GameState.welcomed()
	m.close()
