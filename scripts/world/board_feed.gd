class_name BoardFeed
extends RefCounted
## Vue en jeu du grand écran (Board), pendant la cinématique d'une nouvelle partie (Tutorial) : l'image d'une caméra
## sur tout l'écran et un sous-titre en bas, sur un dégradé sombre, ligne par ligne ; « {bill} » y devient l'icône
## de l'argent, à sa place dans sa ligne.

static var _shade: GradientTexture2D


## Montre l'image tex, sous-titrée de la clé caption ; la vue déjà là, seul le sous-titre change.
static func show(b: Board, tex: Texture2D, caption: String) -> void:
	b.feed.tex = tex
	b.feed.caption = caption
	if b.page != "feed":
		b._go("feed")
	elif is_instance_valid(b.feed.get("lines")):
		_caption(b)


## Fondu de l'image et du sous-titre : 0 noir, 1 plein.
static func dim(b: Board, k: float) -> void:
	var view = b.feed.get("view")
	if b.page == "feed" and is_instance_valid(view):
		view.modulate = Color(k, k, k)
		b.feed.lines.modulate.a = k


static func build(b: Board) -> void:
	var root := b.screen.root
	var black := ColorRect.new()  # derrière l'image, le temps que la caméra rende
	black.color = Color.BLACK
	root.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := _rect(root, b.feed.tex)
	view.modulate = Color.BLACK  # chaque plan arrive en fondu (dim)
	_rect(root, _gradient())
	var lines := VBoxContainer.new()  # posé en bas, grandit vers le haut avec le nombre de lignes
	lines.add_theme_constant_override("separation", -6)
	lines.modulate.a = 0.0
	root.add_child(lines)
	lines.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lines.grow_vertical = Control.GROW_DIRECTION_BEGIN
	lines.offset_top = -22.0
	lines.offset_bottom = -22.0
	b.feed.view = view
	b.feed.lines = lines
	_caption(b)


static func _rect(parent: Control, tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	parent.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r


## Sous-titre cerné de noir : lisible sur n'importe quelle image.
static func _caption(b: Board) -> void:
	var lines: VBoxContainer = b.feed.lines
	for c in lines.get_children():
		c.free()
	for line in b.tr(b.feed.caption).split("\n"):
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		lines.add_child(row)
		var parts := line.split("{bill}")
		for k in parts.size():
			if k > 0:
				UiKit.icon(row, "bill", 52)
			var text := parts[k].strip_edges()
			if not text.is_empty():
				var l := UiKit.label(row, text, 36)
				l.add_theme_constant_override("outline_size", 10)
				l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))


## Bas de l'écran assombri, sous le sous-titre.
static func _gradient() -> GradientTexture2D:
	if _shade == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0))
		g.set_color(1, Color(0, 0, 0, 0.8))
		g.set_offset(0, 0.35)  # deux lignes de sous-titre
		_shade = GradientTexture2D.new()
		_shade.gradient = g
		_shade.fill_from = Vector2(0, 0)
		_shade.fill_to = Vector2(0, 1)
		_shade.width = 4
		_shade.height = 64
	return _shade
