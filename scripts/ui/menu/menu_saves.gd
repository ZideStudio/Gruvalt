class_name MenuSaves
extends RefCounted
## Page Sauvegardes du menu (PauseMenu) : les emplacements de cette édition (GameState.slots), trois par page. Chevron
## droit dès que la page est pleine (ou que la suivante sert déjà), chevron gauche hors de la première. Chaque
## emplacement montre la vignette de son étage (SaveShot), son nom (solo ou multijoueur et sa date,
## GameState._auto_name ; renommable au clavier, SaveNameField ; police réduite jusqu'à NAME_MIN pour tenir, sinon coupé
## d'une ellipse, en entier dans une infobulle), son argent et son étage le plus haut (entre parenthèses, celui où l'on
## s'est arrêté s'il diffère). Une partie finie en démo ou en bêta porte une pastille penchée (_badge). Jouer charge
## l'emplacement et rend la main au jeu ; Supprimer demande confirmation (MenuModal). « Retour » en bas à gauche.

const NAME_MAX := 32
const NAME := 12  # taille du nom, réduite jusqu'à NAME_MIN s'il est long
const NAME_MIN := 9
const PER_PAGE := 3
const WIDTH := 160.0
const HEIGHT := 196.0  # au-dessus du contenu d'une carte pleine : même taille, vide ou non
const TEXT := 12  # détail des cartes
const CHEVRON := Vector2(30, 60)
const TILT := 0.13  # pastille d'une partie finie (rad)
const OVER := Vector2(12, -9)  # elle dépasse du coin de la carte d'autant

static var field: SaveNameField  # saisie du nom en cours


static func build(m: PauseMenu, parent: Control) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	parent.add_child(column)
	UiKit.title(column, m.tr("SAVES"), 26)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(push)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	var pages := ceili(GameState.slots() / float(PER_PAGE))
	m.saves_page = clampi(m.saves_page, 0, pages - 1)
	var first := m.saves_page * PER_PAGE + 1
	var full := true
	for i in range(first, first + PER_PAGE):
		full = full and not GameState.save_info(i).is_empty()
	var later := false  # la page suivante sert déjà : on ne la cache pas derrière un emplacement vide
	for i in range(first + PER_PAGE, GameState.slots() + 1):
		later = later or FileAccess.file_exists(GameState.save_path(i))
	_chevron(m, row, "left", m.saves_page > 0, -1)
	for i in range(first, first + PER_PAGE):
		_card(m, row, i)
	_chevron(m, row, "right", m.saves_page < pages - 1 and (full or later), 1)
	if m.renaming > 0:
		UiKit.label(column, m.tr("TYPE_NAME"), TEXT, UiKit.DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var push2 := Control.new()
	push2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(push2)
	PauseMenu.item(column, m.tr("BACK"), m._go.bind("menu"), MenuSettings.TAB, true)  # en bas à gauche, comme partout
	if m.confirm > 0:
		_ask(m)


## Triangle qui tourne la page ; absent, sa place reste réservée (les cartes ne bougent pas).
static func _chevron(m: PauseMenu, row: HBoxContainer, kind: String, on: bool, step: int) -> void:
	if not on:
		var hole := Control.new()
		hole.custom_minimum_size = CHEVRON
		row.add_child(hole)
		return
	var btn := Button.new()
	btn.custom_minimum_size = CHEVRON
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var icon := Icon.new(kind, Color.WHITE)
	icon.modulate = UiKit.TEXT
	btn.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.mouse_entered.connect(func(): icon.modulate = UiKit.ACCENT)
	btn.mouse_exited.connect(func(): icon.modulate = UiKit.TEXT)
	btn.pressed.connect(func():
		m.saves_page += step
		m.confirm = 0
		m.renaming = 0
		m._go("saves"))
	row.add_child(btn)


static func _card(m: PauseMenu, row: HBoxContainer, i: int) -> void:
	var info := GameState.save_info(i)
	var on := i == GameState.current
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(WIDTH, HEIGHT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.4)
	style.border_color = UiKit.ACCENT if on else Color(1, 1, 1, 0.14)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	card.add_theme_stylebox_override("panel", style)
	row.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)
	var shot := TextureRect.new()
	shot.custom_minimum_size = Vector2(WIDTH - 12, (WIDTH - 12) * 9 / 16)
	shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if FileAccess.file_exists(GameState.shot_path(i)):
		var img := Image.load_from_file(GameState.shot_path(i))
		if img:
			shot.texture = ImageTexture.create_from_image(img)
	box.add_child(shot)
	if info.is_empty():
		UiKit.label(box, m.tr("EMPTY_SLOT"), TEXT + 1, UiKit.DIM)
		_push(box)
		PauseMenu.item(box, m.tr("NEW_GAME"), _play.bind(m, i), TEXT + 1)
		return
	if m.renaming == i:
		field = SaveNameField.new(m.name_buffer, NAME)
		box.add_child(field)
	else:
		_name(m, box, str(info.get("name", "")))
	var money := HBoxContainer.new()
	box.add_child(money)
	UiKit.icon(money, "bill", 14)
	UiKit.label(money, UiKit.money(info.get("money", 0.0)), TEXT)
	var top := int(info.get("max_floor", -13))
	var at := int(info.get("floor", top))
	var phase := int(info.get("phase", 1))
	var where: String = (m.tr("SAVE_PHASE") % phase if phase > 1 else "") + m.tr("FLOOR_N") % top
	UiKit.label(box, where + ("  (%d)" % at if at != top else ""), TEXT - 1, UiKit.DIM)
	if info.get("too_new", false):  # sauvegarde d'une version plus récente du jeu : gardée, pas jouable ici
		UiKit.label(box, m.tr("SAVE_TOO_NEW"), TEXT - 1, Color(1, 0.4, 0.3)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_push(box)
	PauseMenu.item(box, m.tr("CURRENT_GAME") if on else m.tr("PLAY"), _play.bind(m, i), TEXT + 1).disabled = on or info.get("too_new", false)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	box.add_child(tools)
	PauseMenu.item(tools, m.tr("RENAME"), _rename.bind(m, i, str(info.get("name", ""))), TEXT)
	PauseMenu.item(tools, m.tr("DELETE"), _delete.bind(m, i), TEXT)
	_badge(m, card, Edition.known(str(info.get("finished", ""))))


## Pastille d'une partie finie dans l'édition done, à cheval sur le coin haut droit de sa carte : finie dans celle-ci, ou
## à reprendre si celle-ci va plus loin (GameState.resume l'ôte une fois reprise).
static func _badge(m: PauseMenu, card: Control, done: String) -> void:
	if done.is_empty():
		return
	var again := Edition.past(done)
	var over := Control.new()  # par-dessus la carte, sans place dans sa mise en page
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(over)
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := UiKit.TEXT if again else UiKit.ACCENT
	var style := UiKit.flat(fill, 0, Color(0.05, 0.05, 0.06))
	style.set_border_width_all(2)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 1
	style.content_margin_bottom = 2
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 1
	style.shadow_offset = Vector2(2, 3)
	tag.add_theme_stylebox_override("panel", style)
	over.add_child(tag)
	var l := UiKit.label(tag, m.tr("SAVE_RESUME" if again else "SAVE_DONE_" + done.to_upper()), TEXT, Color(0.08, 0.07, 0.06))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("line_spacing", -4)
	tag.size = tag.get_combined_minimum_size()
	tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
	tag.position += OVER
	tag.pivot_offset = tag.size / 2.0
	tag.rotation = TILT


## Nom de la sauvegarde, sur une ligne : police réduite pour qu'il tienne, sinon coupé d'une ellipse et montré en
## entier dans une infobulle.
static func _name(m: PauseMenu, box: VBoxContainer, title: String) -> void:
	var room := WIDTH - 12.0
	var font := NAME
	while font > NAME_MIN and _width(title, font) > room:
		font -= 1
	var l := UiKit.label(box, title, font, UiKit.TEXT)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.y = UiKit.TEXT_FONT.get_height(UiKit.size(NAME))  # même hauteur : les cartes restent alignées
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if _width(title, font) > room:
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		MenuTip.attach(m, l, func() -> String: return title)


static func _width(s: String, font: int) -> float:
	return UiKit.TEXT_FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.size(font)).x


## Écart qui pousse les actions en bas de la carte : elles s'alignent d'une carte à l'autre.
static func _push(box: VBoxContainer) -> void:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(c)


## Charge l'emplacement et rend la main au jeu ; le monde se reconstruit après le signal en cours.
static func _play(m: PauseMenu, i: int) -> void:
	m.close()
	GameState.switch_save(i)
	m.world.restart.call_deferred()


static func _rename(m: PauseMenu, i: int, current: String) -> void:
	m.renaming = i
	m.name_buffer = current
	m.confirm = 0
	m._go("saves")


## Ouvre la confirmation (m.confirm) : la page la rouvre à chaque reconstruction.
static func _delete(m: PauseMenu, i: int) -> void:
	m.confirm = i
	m.renaming = 0
	m._go("saves")


static func _ask(m: PauseMenu) -> void:
	var i := m.confirm
	var info := GameState.save_info(i)
	if info.is_empty():
		m.confirm = 0
		return
	var no := func() -> void:
		m.confirm = 0
		m._go("saves")
	var text := m.tr("DELETE_SAVE_TEXT") % str(info.get("name", ""))
	if i == GameState.current:
		text += " " + m.tr("DELETE_SAVE_CURRENT")
	MenuModal.open(m, m.tr("DELETE_SAVE_TITLE"), text, m.tr("DELETE"), _erase.bind(m, i), no)


static func _erase(m: PauseMenu, i: int) -> void:
	m.confirm = 0
	GameState.delete_save(i)
	if i == GameState.current:  # la partie en cours recommence de zéro : directement en jeu
		m.close()
		m.world.restart.call_deferred()
	else:
		m._go("saves")


## Saisie du nom : Entrée valide, Échap annule ; le reste va au champ (SaveNameField), sans refaire la page.
static func key(m: PauseMenu, e: InputEventKey) -> void:
	match e.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if m.name_buffer.strip_edges() != "":
				GameState.rename_save(m.renaming, m.name_buffer.strip_edges())
			m.renaming = 0
		KEY_ESCAPE:
			m.renaming = 0
		_:
			if is_instance_valid(field):
				field.key(e, NAME_MAX)
				m.name_buffer = field.text  # une page refaite entre-temps repart de là
			return
	m._go("saves")
