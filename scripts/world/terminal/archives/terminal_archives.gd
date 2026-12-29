class_name TerminalArchives
extends RefCounted
## Archives du terminal (toujours là) : relire chaque carte d'information déjà vue, les règles des épreuves et des boss.
## En haut, un sous-onglet par catégorie (ArchivesIndex) : pas encore découverte, silhouette noire et nom brouillé ; à sa
## découverte, une pastille jusqu'à ce qu'on l'ouvre. À gauche, ses fiches, celles pas encore vues au titre brouillé ; à
## droite, la fiche choisie : son image (InfoShot rendu quelques images puis figé, ou InfoArt), son titre et son texte,
## touches à jour. La page s'ouvre sur la première fiche nouvelle, sinon sur la dernière lue (GameState.guide, sauvée :
## on revient rarement ici), la liste ouverte sur elle. Terminal.sub retient la fiche affichée, dont la catégorie se
## déduit, ou la catégorie elle-même si rien ne s'y lit encore.

const LIST_W := 170.0
const IMAGE := Vector2(196, 98)


static func build(t: Terminal) -> void:
	var pend := TerminalNews.pending(["guide:", "arch:"])
	if t.sub.is_empty():
		t.sub = _first(pend)
	var pick := t.sub
	var cat := pick if pick in ArchivesIndex.ORDER else ArchivesIndex.category(pick)
	if cat.is_empty() or not ArchivesIndex.open(cat):
		cat = ArchivesIndex.ORDER[0]
	t.tail = ArchivesIndex.label(t, cat).to_upper()
	GameState.journal.see("arch:" + cat)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	t.content.add_child(tabs)
	for c in ArchivesIndex.ORDER:
		_tab(t, tabs, c, c == cat, pend)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	t.content.add_child(row)
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", TerminalKit.box())
	left.custom_minimum_size.x = LIST_W
	row.add_child(left)
	var names := TerminalKit.scroller(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var buttons := {}
	for id in ArchivesIndex.cards(cat):
		var b := _line(t, names, id, "guide:" + id in pend)
		if not b.disabled:
			buttons[id] = b
			b.pressed.connect(func() -> void:  # la fiche change à droite ; la liste garde sa position
				for k in buttons:
					_mark(buttons[k], k == id)
				_read(t, right, id))
	if not buttons.has(pick):
		return
	_mark(buttons[pick], true)
	TerminalKit.keep(t, names, "arch:" + cat, buttons[pick])
	_read(t, right, pick)


## Fiche où s'ouvrir, dans la catégorie cat ou dans toutes : la première nouvelle, sinon la dernière lue, sinon la
## première vue ("" : aucune).
static func _first(pend: Array, cat := "") -> String:
	var ids := []
	for c in ArchivesIndex.ORDER:
		if ArchivesIndex.open(c) and (cat.is_empty() or c == cat):
			ids += ArchivesIndex.cards(c).filter(ArchivesIndex.seen)
	for id in ids:
		if "guide:" + id in pend:
			return id
	if GameState.guide in ids:
		return GameState.guide
	return ids[0] if not ids.is_empty() else ""


static func _tab(t: Terminal, row: Control, cat: String, on: bool, pend: Array) -> void:
	var open := ArchivesIndex.open(cat)
	var dot := "arch:" + cat in pend or ArchivesIndex.cards(cat).any(func(id): return "guide:" + id in pend)
	var name := ArchivesIndex.label(t, cat).to_upper()
	var why := "EDITION_LOCKED_DESC" if ArchivesIndex.later(cat) else "ARCH_LOCKED"
	TerminalKit.tab(t, row, ArchivesIndex.ICONS[cat], name, open, on, open and dot, func() -> void:
		var id := _first(TerminalNews.pending(["guide:"]), cat)
		t.sub = id if not id.is_empty() else cat
		t._queue(2), name if open else t.tr(why))


## Une fiche dans la liste : son titre, brouillé tant qu'on ne l'a pas vue ; pastille au bout si elle est nouvelle.
static func _line(t: Terminal, names: Control, id: String, fresh: bool) -> Button:
	var b := Button.new()
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.disabled = not ArchivesIndex.seen(id)
	names.add_child(b)
	if b.disabled:
		b.custom_minimum_size.y = 16
		Scramble.make(b, ArchivesIndex.title(t, id)).position = Vector2(6, 2)
		t.describe(b, t.tr("GUIDE_UNSEEN"))
		return b
	b.text = " " + ArchivesIndex.plain(t, id)
	b.set_meta("guide", id)
	_mark(b, false)
	t.describe(b, t.tr("GUIDE_OPEN"))
	if fresh:
		var dot := NotifDot.on(b, 3.0)
		dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		dot.position.x -= 4
	return b


## Fiche choisie dans la liste : plus claire.
static func _mark(b: Button, on: bool) -> void:
	b.modulate = Color(1.25, 1.25, 1.25) if on else Color(1, 1, 1, 0.75)


## Fiche à droite : l'image, puis le titre et le texte (qui défilent s'ils sont longs).
static func _read(t: Terminal, right: Control, id: String) -> void:
	for c in right.get_children():
		c.free()
	t.sub = id
	GameState.guide = id
	if ArchivesIndex.to_read(id) and GameState.journal.see("guide:" + id):  # lue : sa pastille s'en va
		for b in t.content.find_children("*", "Button", true, false):
			if b.has_meta("guide") and b.get_meta("guide") == id:
				for d in b.get_children():
					if d is NotifDot:
						d.queue_free()
		t.refresh_alert()
		GameState.save_game()
	var c := ArchivesIndex.card(t, id)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", TerminalKit.box(Color(0.06, 0.065, 0.075)))
	frame.custom_minimum_size = IMAGE
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	right.add_child(frame)
	if c.image:
		frame.add_child(c.image)
	else:
		UiKit.icon(frame, "guide", 48).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var col := TerminalKit.scroller(right, 3)
	UiKit.rich(col, c.title, Terminal.ICON)
	UiKit.flow(col, c.text, 9, TerminalKit.TEXT)
