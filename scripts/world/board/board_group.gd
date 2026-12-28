class_name BoardGroup
extends RefCounted
## Accueil du grand écran en groupe (multijoueur). Sans caméra choisie : l'accueil habituel (BoardStatus), et la
## liste des joueurs en bas à droite (overlay). Caméra choisie : cette disposition minimale et partagée. En haut au milieu : le pseudo du joueur montré (nous, ou celui qu'on
## regarde) et dessous son argent, son étage et sa phase. Au milieu : la caméra du joueur regardé (SpectateView), ou sa
## carte (ascenseur, boss, épreuve) ; de la neige s'il approche du 0. En bas à gauche : notre argent, et dessous notre
## stockage et notre inventaire en petit. En bas à droite : les joueurs dans l'ordre des places (plus petits s'ils sont
## nombreux), cliquables au réticule : un nom montre sa caméra, un second clic revient à nous.

const OUTLINE := 6  ## contour des textes posés sur l'image d'un autre joueur
const STOCK := Color(0.16, 0.16, 0.17)  ## fond d'une réserve, sur celui de nos stats


static func build(b: Board, parent: Control) -> void:
	var sv: SpectateView = b.spectate
	var watched := Net.watching if sv else 0
	if watched:
		_view(b, sv)
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(area)
	_header(b, area, watched, sv)
	_mine(b, area)
	_players(b, area, watched)


## Accueil habituel : seulement la liste des joueurs, en bas à droite, par-dessus.
static func overlay(b: Board) -> void:
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.screen.root.add_child(area)
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP]:
		area.set_offset(side, 22)
	for side in [SIDE_RIGHT, SIDE_BOTTOM]:
		area.set_offset(side, -22)
	_players(b, area, 0)


## Le fond : sa caméra, ou une carte ; de la neige par-dessus quand il approche du 0.
static func _view(b: Board, sv: SpectateView) -> void:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.screen.root.add_child(layer)
	b.screen.root.move_child(layer, 1)  # juste au-dessus du fond de l'écran
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scramble := int(sv.view.get("scramble", 0))
	if sv.live():
		var tex := TextureRect.new()
		tex.texture = sv.vp.get_texture()
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex.modulate = Color(0.85, 0.85, 0.85)  # l'écran remonte l'image (gain) : ses blancs ne doivent pas baver
		layer.add_child(tex)
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if scramble > 0:
		var snow := ColorRect.new()
		var sh := Shader.new()
		sh.code = ArtShaders.STATIC
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("amount", scramble / 255.0)
		snow.material = mat
		snow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(snow)
		snow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if sv.live() and scramble < 255:
		return
	var state := int(sv.view.get("state", -1))
	var text := b.tr("NET_WAIT")
	if state == Wire.View.BOSS:  # tout le combat est brouillé chez lui, ses épreuves comprises
		text = b.tr("NET_VIEW_BOSS")
	elif state == Wire.View.TRIAL:  # brouillée chez lui : le groupe a la sienne au même moment
		text = b.tr("NET_VIEW_TRIAL")
	elif scramble >= 255 or state == Wire.View.SCRAMBLED:
		text = b.tr("NET_VIEW_LOST")
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outline(UiKit.title(center, text, 52))


## En haut au milieu : pseudo, puis argent, étage et phase du joueur montré.
static func _header(b: Board, area: Control, watched: int, sv: SpectateView) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -2)
	area.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var info := Net.info(watched) if watched else {"f": GameState.floor_num, "p": GameState.phase}
	var who := GameState.prisoner_label(Net.name_of(watched), int(info.get("n", 0))) if watched else GameState.player_name()
	_center(_outline(UiKit.label(box, who, 34, UiKit.TEXT)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	if watched and sv.money >= 0.0:
		_outline(UiKit.label(row, UiKit.money(sv.money), 26, UiKit.TEXT))
		UiKit.icon(row, "bill", 24)
	var bits := PackedStringArray()
	if info.has("f"):
		bits.append(b.tr("NET_FLOOR") % int(info.f))
	if info.has("p"):
		bits.append(NetPeople.rank(int(info.p)))
	_outline(UiKit.label(row, "  ·  ".join(bits), 26, UiKit.DIM))
	var note := _note(b, sv) if watched else ""
	if not note.is_empty():
		_center(_outline(UiKit.label(box, note, 22, UiKit.ACCENT)))


## Ce qu'il fait, sous ses stats : son trajet en ascenseur.
static func _note(b: Board, sv: SpectateView) -> String:
	var state := int(sv.view.get("state", -1))
	var target := int(sv.view.get("target", 0))
	if state == Wire.View.ELEVATOR:
		return b.tr("NET_VIEW_ELEVATOR") % target
	return ""


## En bas à gauche : notre argent, puis stockage et inventaire en petit.
static func _mine(b: Board, area: Control) -> void:
	var outer := _panel(UiKit.PANEL)  # opaque : l'image de l'autre joueur, dessous, le rendait illisible ; un fond par réserve
	area.add_child(outer)
	outer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	outer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	outer.add_child(box)
	var money := HBoxContainer.new()
	money.add_theme_constant_override("separation", 8)
	box.add_child(money)
	b.money_label = _outline(UiKit.logo(money, UiKit.money(GameState.money), 40))
	b.money_label.set_meta("roll", GameState.money)  # point de départ des chiffres qui roulent (Roll)
	UiKit.icon(money, "bill", 36)
	_stock(b, box, "crate", BoardStatus._counts(GameState.storage), "")
	if BoardStatus.show_bag():
		_stock(b, box, "vacuum", BoardStatus._counts(GameState.inventory), "%d/%d" % [GameState.bag_count(), GameState.bag_capacity()])


static func _stock(b: Board, parent: Control, icon: String, items: Dictionary, note: String) -> void:
	var back := _panel(STOCK)
	parent.add_child(back)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	back.add_child(row)
	UiKit.icon(row, icon, 24)
	if not note.is_empty():
		UiKit.label(row, note, 18, UiKit.DIM)
	if items.is_empty():
		UiKit.label(row, b.tr("EMPTY"), 18, UiKit.DIM)
	for m in Stash.order(items):
		UiKit.icon(row, "cube", 16, Economy.color(m))
		_outline(UiKit.label(row, str(int(items[m])), 18))


## En bas à droite : les joueurs, plus petits s'ils sont nombreux ; un clic montre sa caméra, un autre revient à nous.
static func _players(b: Board, area: Control, watched: int) -> void:
	var box := VBoxContainer.new()
	area.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var seen: int = b.world.feed.watchers.size()
	if not watched and seen > 0:
		var eye := _outline(UiKit.label(box, b.tr("NET_WATCHED") % seen, 14, UiKit.DIM))
		eye.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var count := Net.seats.size()
	var size := 18 if count <= 4 else (15 if count <= 7 else 12)
	box.add_theme_constant_override("separation", 3 if count <= 7 else 1)
	for id in NetPeople.ranking():  # du plus avancé au moins avancé
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_END
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
		var text := Net.name_of(id) + "   " + NetPeople.where(id)
		var info := Net.info(id) if id != Net.me() else {}  # le nôtre est au milieu de l'écran, en direct
		if id == Net.me():
			_outline(UiKit.label(row, text + "  " + b.tr("NET_YOU"), size, UiKit.DIM))
		else:
			_player_button(row, text, size, id, watched)
		if info.has("m"):  # argent des autres, toutes les 3 s environ
			_outline(UiKit.label(row, UiKit.money(info.m), size, UiKit.TEXT))
			UiKit.icon(row, "bill", size)


static func _player_button(row: HBoxContainer, text: String, size: int, id: int, watched: int) -> void:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	btn.add_theme_font_size_override("font_size", UiKit.size(size))
	if id == watched:
		btn.add_theme_color_override("font_color", UiKit.ACCENT)
	btn.pressed.connect(Net.watch.bind(0 if id == watched else id))
	row.add_child(btn)


## Fond arrondi, discret, sous un groupe d'éléments.
static func _panel(c: Color) -> PanelContainer:
	var style := StyleBoxFlat.new()
	style.bg_color = c
	style.set_corner_radius_all(6)
	style.set_content_margin_all(5)
	style.content_margin_left = 8
	style.content_margin_right = 8
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style)
	return p


static func _outline(l: Label) -> Label:
	l.add_theme_constant_override("outline_size", OUTLINE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l


static func _center(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
