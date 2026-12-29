class_name NetAvatars
extends RefCounted
## Avatars Steam des joueurs (menu Multijoueur) : la petite image (32 px) vérifiée par le lien (taille, tampon),
## gardée en texture, affichée en pixels francs (filtre nearest) dans un cadre noir. Pas encore arrivée : un carré à
## l'initiale du pseudo, remplacé sur place quand elle arrive (Net.avatar_loaded, ou son profil reçu), sans refaire la
## page. L'image posée, le carré (fond, initiale) disparaît : une ligne estompée ne le laisse pas voir à travers.

static var _cache := {}  ## id -> ImageTexture
static var _waiting := {}  ## id -> [WeakRef de TextureRect]
static var _wired := false


## Avatar de id, px de côté ; name : pour l'initiale, tint : fond du carré d'attente.
static func make(parent: Control, id: int, name: String, px: int, tint := UiKit.DIM) -> Control:
	_wire()
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(px, px)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiKit.flat(tint.darkened(0.55), 0, Color.BLACK)
	box.set_border_width_all(1)
	frame.add_theme_stylebox_override("panel", box)
	parent.add_child(frame)
	var l := UiKit.label(frame, name.left(1).to_upper(), maxi(8, px / 2), tint.lightened(0.3))
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := TextureRect.new()
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tex)
	tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex.offset_left = 1
	tex.offset_top = 1
	tex.offset_right = -1
	tex.offset_bottom = -1
	tex.set_meta("initial", l)
	var t := texture(id)
	if t:
		_fill(tex, t)
	elif id > 0:
		var list: Array = _waiting.get_or_add(id, [])
		list.append(weakref(tex))
	return frame


static func texture(id: int) -> ImageTexture:
	if _cache.has(id):
		return _cache[id]
	var img := Net.avatar(id)
	if img == null:
		return null
	_cache[id] = ImageTexture.create_from_image(img)
	return _cache[id]


static func _wire() -> void:
	if _wired:
		return
	_wired = true
	Net.avatar_loaded.connect(func(id: int) -> void: _arrived(id))
	Net.member_info_changed.connect(func(id: int) -> void: _arrived(id))  # profil reçu : son avatar peut suivre


static func _arrived(id: int) -> void:
	if not _waiting.has(id):
		return
	_cache.erase(id)
	var t := texture(id)
	if t == null:
		return
	for w: WeakRef in _waiting[id]:
		var r = w.get_ref()
		if r:
			_fill(r, t)
	_waiting.erase(id)


## Pose l'image et ôte le carré d'attente dessous (le bord noir reste).
static func _fill(tex: TextureRect, t: Texture2D) -> void:
	tex.texture = t
	var l = tex.get_meta("initial") if tex.has_meta("initial") else null
	if is_instance_valid(l):
		l.hide()
	var box := tex.get_parent().get_theme_stylebox("panel") as StyleBoxFlat
	if box:
		box.bg_color.a = 0.0
