class_name BoardSaves
extends RefCounted
## Page Sauvegardes du grand écran : trois emplacements solo. Chacun montre la vignette de son étage (SaveShot),
## son nom (la date de création, renommable au clavier), son argent et son étage le plus haut (entre parenthèses,
## celui où l'on s'est arrêté s'il diffère). Jouer charge l'emplacement ; Supprimer demande confirmation.

const NAME_MAX := 24
const WIDTH := 184.0


static func build(b: Board, parent: Control) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	parent.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	UiKit.title(top, b.tr("SAVES"), 26)
	UiKit.spacer(top)
	_small(top, b.tr("BACK"), b._go.bind("menu"), 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	for i in range(1, GameState.SAVES + 1):
		_card(b, row, i)
	if b.renaming > 0:
		UiKit.label(column, b.tr("TYPE_NAME"), 15, UiKit.DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


static func _card(b: Board, row: HBoxContainer, i: int) -> void:
	var info := GameState.save_info(i)
	var on := i == GameState.current
	var card := PanelContainer.new()
	card.custom_minimum_size.x = WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.06)
	style.border_color = UiKit.ACCENT if on else Color(1, 1, 1, 0.12)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	card.add_theme_stylebox_override("panel", style)
	row.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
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
		UiKit.label(box, b.tr("EMPTY_SLOT"), 17, UiKit.DIM)
		_small(box, b.tr("NEW_GAME"), _play.bind(b, i), 0)
		return
	var title: String = b.name_buffer + "_" if b.renaming == i else str(info.get("name", ""))
	UiKit.label(box, title, 17, UiKit.ACCENT if b.renaming == i else UiKit.TEXT).clip_text = true
	var money := HBoxContainer.new()
	box.add_child(money)
	UiKit.icon(money, "bill", 20)
	UiKit.label(money, UiKit.money(info.get("money", 0.0)), 17)
	var top := int(info.get("max_floor", -13))
	var at := int(info.get("floor", top))
	UiKit.label(box, b.tr("FLOOR_N") % top + ("  (%d)" % at if at != top else ""), 15, UiKit.DIM)
	var play := _small(box, b.tr("CURRENT_GAME") if on else b.tr("PLAY"), _play.bind(b, i), 0)
	play.disabled = on
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 4)
	box.add_child(tools)
	_small(tools, b.tr("RENAME"), _rename.bind(b, i, str(info.get("name", ""))), 0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var del := _small(tools, b.tr("SURE") if b.confirm == i else b.tr("DELETE"), _delete.bind(b, i), 0)
	del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if b.confirm == i:
		del.add_theme_color_override("font_color", Color(1, 0.4, 0.3))


static func _small(parent: Control, text: String, fn: Callable, width: float) -> Button:
	var btn := UiKit.button(parent, text, fn, Vector2(width, 30))
	btn.add_theme_font_size_override("font_size", UiKit.size(15))
	return btn


## Charge l'emplacement : le grand écran fait partie de l'étage reconstruit, d'où la reconstruction différée.
static func _play(b: Board, i: int) -> void:
	b.screen.unfocus()
	GameState.switch_save(i)
	b.world.restart.call_deferred()


static func _rename(b: Board, i: int, current: String) -> void:
	b.renaming = i
	b.name_buffer = current
	b.confirm = 0
	b._go("saves")


static func _delete(b: Board, i: int) -> void:
	if b.confirm != i:
		b.confirm = i
		b._go("saves")
		return
	b.confirm = 0
	GameState.delete_save(i)
	if i == GameState.current:
		b.screen.unfocus()
		b.world.restart.call_deferred()
	else:
		b._go("saves")


## Saisie du nom : Entrée valide, Échap annule.
static func key(b: Board, e: InputEventKey) -> bool:
	match e.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if b.name_buffer.strip_edges() != "":
				GameState.rename_save(b.renaming, b.name_buffer.strip_edges())
			b.renaming = 0
		KEY_ESCAPE:
			b.renaming = 0
		KEY_BACKSPACE:
			b.name_buffer = b.name_buffer.left(-1)
		_:
			if e.unicode >= 32 and b.name_buffer.length() < NAME_MAX:
				b.name_buffer += String.chr(e.unicode)
	b._go("saves")
	return true
