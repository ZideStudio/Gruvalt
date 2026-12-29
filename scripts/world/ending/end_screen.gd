class_name EndScreen
extends RefCounted
## Écran de fin de la démo et de la bêta fermée (EditionEnd), une page du menu (PauseMenu) sur fond noir : le merci tout en
## haut, ce qui attend le joueur dans la version complète (FeatureList, sous son petit titre) et, tout en bas, la liste de
## souhaits de Steam (grisée tant que Edition.STEAM_URL est vide) et « Menu principal » (aussi sur Échap), d'où il peut
## commencer une autre partie. En démo, la liste est longue : sur deux colonnes, les vues moins larges. À côté, trois vues du jeu l'une au-dessus de l'autre, posées un peu de travers (EndViews).

const PAGE := "end"
const LIST := 336.0  # largeur de la liste (px)
const COL := 226.0  # sur deux colonnes, celle de chacune
const PER_COL := 6  # au-delà, seconde colonne
const SHOT := Vector2(204, 114)
const NARROW := Vector2(116, 114)  # vue à côté de deux colonnes
const LAP := 9.0  # une vue recouvre la précédente d'autant (px)
const SLIDE := [Vector2(-3, 0), Vector2(5, 0), Vector2(-5, 0)]  # décalage de chaque vue
const TILTS := [-0.035, 0.03, -0.022]
const FRAME := 3  # bord clair des vues (px)
const STEAM := Color(0.4, 0.75, 0.96)
const STEAM_BG := Color(0.1, 0.15, 0.21)


static func build(m: PauseMenu, parent: Control) -> void:
	var lines := FeatureList.after(Edition.mode())
	var two := lines.size() > PER_COL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8 if two else 12)
	parent.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	UiKit.title(col, m.tr("END_THANKS"), 26)
	UiKit.label(col, m.tr("END_" + Edition.mode().to_upper()), 15, UiKit.TEXT)
	col.add_child(PauseMenu._push())
	UiKit.title(col, m.tr("END_FULL"), 11, UiKit.TEXT)
	col.add_child(PauseMenu._gap(3))
	FeatureList.build(col, lines, COL if two else LIST, 2 if two else 1, 0.4)
	col.add_child(PauseMenu._push())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	col.add_child(foot)
	_wishlist(m, foot)
	PauseMenu.item(foot, m.tr("MAIN_MENU"), EditionEnd.leave.bind(m), 15, true).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_views(m, row, NARROW if two else SHOT)
	m.dismiss = EditionEnd.leave.bind(m)


## Bouton vers la page Steam, logo compris ; sans page, il reste là, grisé.
static func _wishlist(m: PauseMenu, parent: Control) -> void:
	var on := not Edition.STEAM_URL.is_empty()
	var b := PauseMenu.item(parent, m.tr("WISHLIST"), func() -> void: OS.shell_open(Edition.STEAM_URL), 13)
	b.disabled = not on
	b.icon = _gap_icon()
	b.add_theme_constant_override("h_separation", 0)
	for s in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var hot: bool = s in ["hover", "pressed", "hover_pressed"]
		var box := UiKit.flat(STEAM_BG.lightened(0.08 if hot else 0.0) if on else Color(0.09, 0.09, 0.1), 0,
			(STEAM if hot else STEAM.darkened(0.35)) if on else Color(1, 1, 1, 0.13))
		box.set_border_width_all(2)
		box.content_margin_left = 8
		box.content_margin_right = 10
		b.add_theme_stylebox_override(s, box)
	var logo := UiKit.icon(b, "steam", 18, STEAM if on else MenuTheme.OFF)
	logo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_KEEP_SIZE)
	logo.position.x += 8.0


## Place du logo dans le bouton : une image vide, l'icône est dessinée par-dessus.
static func _gap_icon() -> Texture2D:
	var img := Image.create_empty(25, 18, false, Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(img)


## Les vues, l'une au-dessus de l'autre, chacune dans son cadre clair de taille shot, un peu de travers.
static func _views(m: PauseMenu, parent: Control, shot: Vector2) -> void:
	var views := EndViews.make(m.world, shot == NARROW)
	var pile := Control.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.custom_minimum_size = Vector2(shot.x + 12.0, shot.y * views.size() - LAP * (views.size() - 1))
	pile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(pile)
	for i in views.size():
		var frame := Panel.new()
		var style := UiKit.flat(Color(0.1, 0.1, 0.11), 0, Color(0.86, 0.85, 0.8))
		style.set_border_width_all(FRAME)
		style.shadow_color = Color(0, 0, 0, 0.7)
		style.shadow_size = 3
		style.shadow_offset = Vector2(2, 3)
		frame.add_theme_stylebox_override("panel", style)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.size = shot
		frame.position = Vector2(6, (shot.y - LAP) * i) + SLIDE[i]
		frame.pivot_offset = shot / 2.0
		frame.rotation = TILTS[i]
		pile.add_child(frame)
		var view: Control = views[i]
		frame.add_child(view)
		view.position = Vector2.ONE * FRAME
		view.size = shot - Vector2.ONE * FRAME * 2.0
		frame.modulate.a = 0.0
		var t := frame.create_tween().set_parallel()
		t.tween_property(frame, "modulate:a", 1.0, 0.3).set_delay(0.5 + 0.18 * i)
		t.tween_property(frame, "rotation", TILTS[i], 0.35).from(TILTS[i] * 3.0).set_delay(0.5 + 0.18 * i).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
