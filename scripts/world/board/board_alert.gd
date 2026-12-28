class_name BoardAlert
extends RefCounted
## Page d'alerte du grand écran (Board), pendant un boss ou une épreuve : un texte énorme en Science Gothic, centré sur
## tout l'écran, fond et texte aux couleurs de b.alert (BossTrial les alterne ; rush : un fond qui file, BoardRush). Sous-titre facultatif, en Jersey, en
## dessous. À la place du texte, des mots de couleurs différentes, ou des icônes (épreuve « répète les mouvements »).

const SUB := 42  # taille du sous-titre
const LONG := 1.35  # sous-titre long (règles d'une épreuve) : plus gros, sur plusieurs lignes
const LONG_TITLE := 0.24  # avec lui, le titre ne prend que cette part de la hauteur : le texte tient en entier


static func build(b: Board) -> void:
	b.alert_rect = ColorRect.new()
	b.screen.root.add_child(b.alert_rect)
	b.alert_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.alert_rush = BoardRush.new()
	b.screen.root.add_child(b.alert_rush)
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
	b.alert_words = VBoxContainer.new()
	b.alert_words.add_theme_constant_override("separation", 0)
	box.add_child(b.alert_words)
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
	b.alert_rush.visible = b.alert.get("rush", false)
	b.alert_label.add_theme_color_override("font_color", b.alert.fg)
	b.alert_sub.add_theme_color_override("font_color", b.alert.fg)
	var sub: String = b.alert.get("sub", "")
	b.alert_sub.text = sub
	b.alert_sub.visible = not sub.is_empty()
	var room := Vector2(b.res) * Vector2(0.92, 0.88)
	var long: bool = b.alert.get("long", false)
	b.alert_sub.add_theme_font_size_override("font_size", UiKit.size(roundi(SUB * (LONG if long else 1.0))))
	b.alert_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if long else TextServer.AUTOWRAP_OFF
	b.alert_sub.custom_minimum_size.x = room.x * 0.9 if long else 0.0
	if not long and not sub.is_empty():
		b.alert_sub.add_theme_font_size_override("font_size", _sub_size(b.alert_sub, sub, room.x))
	if long:
		room.y = b.res.y * LONG_TITLE
	elif not sub.is_empty():
		room.y -= b.alert_sub.get_minimum_size().y
	var words: Array = b.alert.get("words", [])
	b.alert_label.visible = words.is_empty()
	b.alert_words.visible = not words.is_empty()
	if not words.is_empty():
		_words(b, words, room)
		return
	if b.alert_label.text != b.alert.text or b.alert_label.get_meta("long", false) != long:
		b.alert_label.set_meta("long", long)
		b.alert_label.text = b.alert.text
		b.alert_label.add_theme_font_size_override("font_size", fit(b.alert.text, room))


## Mots colorés un à un ([texte, couleur], ou [icône, couleur, true, légende] : une Icon de ce nom, sa légende
## facultative dessous), sur une ligne (jusqu'à 5) ou deux ; reconstruits seulement s'ils changent.
static func _words(b: Board, words: Array, room: Vector2) -> void:
	var plain := PackedStringArray(words.map(func(wd): return wd[0]))
	var icons: bool = not words.is_empty() and words[0].size() > 2
	var notes: bool = icons and words[0].size() > 3
	var rows := 1 if plain.size() <= 5 else 2
	var per := ceili(plain.size() / float(rows))
	var key := " ".join(plain)
	if b.alert_words.get_meta("key", "") != key:
		b.alert_words.set_meta("key", key)
		for c in b.alert_words.get_children():
			c.free()
		var lines := PackedStringArray()
		for r in rows:
			lines.append(" ".join(plain.slice(r * per, (r + 1) * per)))
		var px := fit("\n".join(lines), room)
		if icons:  # des carrés : autant qu'il en tient par ligne, espaces compris (et la légende sous chacun)
			px = mini(floori(room.x / (per * 1.3)), floori(room.y / (rows * (1.4 if notes else 1.05))))
		b.alert_words.set_meta("size", px)
		for r in rows:
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", roundi(px * 0.3))
			b.alert_words.add_child(row)
			for k in range(r * per, mini((r + 1) * per, plain.size())):
				if icons:
					var cell := VBoxContainer.new()
					cell.add_theme_constant_override("separation", 0)
					row.add_child(cell)
					var ic := Icon.new(plain[k])
					ic.custom_minimum_size = Vector2.ONE * px
					cell.add_child(ic)
					if notes:
						var note := Label.new()
						note.text = words[k][3]
						note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
						note.add_theme_font_size_override("font_size", UiKit.size(roundi(px * 0.2)))
						cell.add_child(note)
					continue
				var l := Label.new()
				l.text = plain[k]
				l.add_theme_font_override("font", UiKit.TITLE_FONT)
				l.add_theme_font_size_override("font_size", px)
				row.add_child(l)
	var at := 0
	for row in b.alert_words.get_children():
		for l in row.get_children():
			var c: Color = words[at][1]
			at += 1
			if l is VBoxContainer:  # icône, et sa légende
				var ic: Icon = l.get_child(0)
				if ic.color != c:
					ic.color = c
					ic.queue_redraw()
				if l.get_child_count() > 1:
					var note: Label = l.get_child(1)
					note.add_theme_color_override("font_color", c)
					UiKit.backed(note, note.get_theme_font_size("font_size"), c.darkened(0.45), c.darkened(0.85))
				continue
			l.add_theme_color_override("font_color", c)


## Plus grande taille de police des titres où le texte tient dans la boîte room.
static func fit(text: String, room: Vector2) -> int:
	var font := UiKit.TITLE_FONT
	var size := 360
	while size > 24:
		var s := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, size)
		if s.x <= room.x and s.y <= room.y:
			break
		size -= 8
	return size


## Sous-titre court, sur une ou deux lignes sans retour automatique : plus petit tant qu'une ligne déborde.
static func _sub_size(l: Label, text: String, width: float) -> int:
	var font := l.get_theme_font("font")
	var px := UiKit.size(SUB)
	while px > UiKit.size(SUB) / 2:
		var widest := 0.0
		for line in text.split("\n"):
			widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		if widest <= width:
			break
		px -= 2
	return px


## Le texte claque sur l'écran : énorme, puis à sa taille.
static func slam(b: Board) -> void:
	if not is_instance_valid(b.alert_label):
		return
	b.alert_label.scale = Vector2.ONE * 1.6
	b.alert_label.create_tween().tween_property(b.alert_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Petit coup de zoom (chaque seconde du décompte).
static func pulse(b: Board) -> void:
	if not is_instance_valid(b.alert_label):
		return
	b.alert_label.scale = Vector2.ONE * 1.1
	b.alert_label.create_tween().tween_property(b.alert_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
