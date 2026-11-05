class_name BoardFeed
extends RefCounted
## Vue en jeu du grand écran (Board), pendant le tutoriel d'une nouvelle partie (Tutorial) : l'image d'une caméra
## sur tout l'écran et, en bas sur un dégradé sombre, l'objectif ligne par ligne précédé de sa case (TickBox) ;
## « {bill} » y devient l'icône de l'argent, « {ore:m} » une pépite du matériau m. L'argent peut s'afficher au milieu. L'état (case cochée, argent) vit
## dans b.feed : la page se reconstruit sans le perdre (retour d'une alerte, vue écran quittée).

const TICK := 44  # côté de la case (px de l'écran)

static var _shade: GradientTexture2D


## Montre l'image tex, sous-titrée de caption (clé ou texte) ; un nouvel objectif repart d'une case vide.
static func show(b: Board, tex: Texture2D, caption: String) -> void:
	if caption != b.feed.caption:
		b.feed.done = 0.0
	b.feed.tex = tex
	b.feed.caption = caption
	b.feed.live = true
	if b.page != "feed":
		b._go("feed")
	elif is_instance_valid(b.feed.get("lines")):
		_caption(b)
		_set_done(b.feed.done, b)


## Fin du tutoriel : la vue en jeu ne revient plus d'elle-même.
static func stop(b: Board) -> void:
	b.feed.live = false
	b.feed.money = false


## Fondu de l'image et du sous-titre : 0 noir, 1 plein.
static func dim(b: Board, k: float) -> void:
	var view = b.feed.get("view")
	if b.page == "feed" and is_instance_valid(view):
		view.modulate = Color(k, k, k)
		b.feed.bar.modulate.a = k


## Objectif atteint : la coche se trace et la case bondit. Le tween part du Board : il survit à la page.
static func tick(b: Board) -> Tween:
	var t := b.create_tween()
	t.tween_method(_set_done.bind(b), 0.0, 1.0, 0.35)
	t.parallel().tween_callback(_pop.bind(b))
	return t


static func _set_done(k: float, b: Board) -> void:
	b.feed.done = k
	var box = b.feed.get("tick")
	if is_instance_valid(box):
		box.done = k


static func _pop(b: Board) -> void:
	var box = b.feed.get("tick")
	if is_instance_valid(box):
		var t: Tween = box.create_tween()
		t.tween_property(box, "scale", Vector2.ONE * 1.3, 0.12)
		t.tween_property(box, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Argent au milieu de l'écran, en direct.
static func money(b: Board, on: bool) -> void:
	b.feed.money = on
	var row = b.feed.get("money_row")
	if is_instance_valid(row):
		row.visible = on
		show_money(b)


## Suit l'argent (Board._on_money, sur la page de la vue en jeu).
static func show_money(b: Board) -> void:
	var l = b.feed.get("money_label")
	if b.feed.get("money", false) and is_instance_valid(l):
		l.text = UiKit.money(GameState.money)


static func build(b: Board) -> void:
	var root := b.screen.root
	var black := ColorRect.new()  # derrière l'image, le temps que la caméra rende
	black.color = Color.BLACK
	root.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := _rect(root, b.feed.tex)
	view.modulate = Color.BLACK  # chaque plan arrive en fondu (dim)
	_rect(root, _gradient())
	var bar := HBoxContainer.new()  # posée en bas, grandit vers le haut avec le nombre de lignes
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 18)
	bar.modulate.a = 0.0
	root.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_top = -22.0
	bar.offset_bottom = -22.0
	var box := TickBox.new()
	box.custom_minimum_size = Vector2(TICK, TICK)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(box)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", -6)
	bar.add_child(lines)
	var row := HBoxContainer.new()  # argent au milieu, au-dessus du sous-titre
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	root.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.offset_top = 18.0
	var label := UiKit.title(row, "", 56, UiKit.TEXT)
	label.add_theme_constant_override("outline_size", 12)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	UiKit.icon(row, "bill", 64).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.feed.view = view
	b.feed.bar = bar
	b.feed.lines = lines
	b.feed.tick = box
	b.feed.money_row = row
	b.feed.money_label = label
	_caption(b)
	_set_done(b.feed.get("done", 0.0), b)
	money(b, b.feed.get("money", false))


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
		row.add_theme_constant_override("separation", 12)
		lines.add_child(row)
		var rest := line
		while true:
			var i := rest.find("{")
			var j := rest.find("}", maxi(i, 0))
			if i < 0 or j < 0:
				break
			_text(row, rest.left(i))
			var token := rest.substr(i + 1, j - i - 1)
			if token == "bill":
				UiKit.icon(row, "bill", 52)
			elif token.begins_with("ore:"):
				UiKit.icon(row, "cube", 40, Economy.color(token.substr(4))).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rest = rest.substr(j + 1)
		_text(row, rest)


static func _text(row: HBoxContainer, text: String) -> void:
	text = text.strip_edges()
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
