class_name BoardAlert
extends RefCounted
## Page d'alerte du grand écran (Board), pendant un boss : un texte énorme en Rubik Pixels, centré sur tout l'écran,
## fond et texte aux couleurs de b.alert (BossEvent les alterne). Sous-titre facultatif, en Jersey, en dessous.

const SUB := 42  # taille du sous-titre


static func build(b: Board) -> void:
	b.alert_rect = ColorRect.new()
	b.screen.root.add_child(b.alert_rect)
	b.alert_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Le conteneur centre le texte à sa taille exacte, même s'il déborde (les lignes sont centrées entre elles).
	var center := CenterContainer.new()
	b.screen.root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	center.add_child(box)
	b.alert_label = Label.new()
	b.alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.alert_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.alert_label.add_theme_font_override("font", UiKit.TITLE_FONT)
	b.alert_label.add_theme_constant_override("line_spacing", 0)
	box.add_child(b.alert_label)
	b.alert_sub = UiKit.label(box, "", SUB)
	b.alert_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var label := b.alert_label
	label.resized.connect(func(): label.pivot_offset = label.size / 2)  # le zoom part du centre
	paint(b)


## Couleurs et texte ; la taille du texte n'est recalculée que s'il change.
static func paint(b: Board) -> void:
	if not is_instance_valid(b.alert_label):
		return
	b.alert_rect.color = b.alert.bg
	b.alert_label.add_theme_color_override("font_color", b.alert.fg)
	b.alert_sub.add_theme_color_override("font_color", b.alert.fg)
	var sub: String = b.alert.get("sub", "")
	b.alert_sub.text = sub
	b.alert_sub.visible = not sub.is_empty()
	if b.alert_label.text != b.alert.text:
		b.alert_label.text = b.alert.text
		var room := Vector2(b.res) * Vector2(0.92, 0.88)
		if not sub.is_empty():
			room.y -= b.alert_sub.get_minimum_size().y
		b.alert_label.add_theme_font_size_override("font_size", fit(b.alert.text, room))
	# Couleurs qui peuvent changer sans le texte (clignotement) : le fond des lettres suit.
	UiKit.backed(b.alert_label, b.alert_label.get_theme_font_size("font_size"), b.alert.fg.darkened(0.45), b.alert.fg.darkened(0.85))


## Plus grande taille de police (Rubik Pixels) où le texte tient dans la boîte room.
static func fit(text: String, room: Vector2) -> int:
	var font := UiKit.TITLE_FONT
	var size := 360
	while size > 24:
		var s := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, size)
		if s.x <= room.x and s.y <= room.y:
			break
		size -= 8
	return size


## Petit coup de zoom (chaque seconde du décompte).
static func pulse(b: Board) -> void:
	if not is_instance_valid(b.alert_label):
		return
	b.alert_label.scale = Vector2.ONE * 1.1
	b.alert_label.create_tween().tween_property(b.alert_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
