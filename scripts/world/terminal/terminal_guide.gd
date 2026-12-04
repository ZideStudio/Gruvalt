class_name TerminalGuide
extends RefCounted
## Tutoriels du terminal (toujours là) : relire chaque carte d'information déjà vue, sur une seule page. À gauche, la
## liste qui défile, par sections —
## premiers pas (étapes du tutoriel passées), astuces (montrées une fois par joueur : Settings « tips »), épreuves déjà
## jouées, boss — les cartes pas encore vues grisées, au titre brouillé ; à droite, la carte choisie : son image
## (InfoShot rendu quelques images puis figé, ou InfoArt), puis son titre et son texte, touches à jour. Choisie par
## défaut : la première fiche nouvelle, sinon la dernière lue (GameState.guide, sauvée : on revient rarement ici),
## la liste ouverte sur elle.

const LIST_W := 170.0
const TRIALS := ["moves", "colors", "fill", "pressure", "targets", "dino", "rain", "freeze", "anomaly", "echo", "lasers", "flight", "gas", "stealth", "flood"]
## Fiches qui ne se lisent qu'ici : une pastille tant qu'elles ne sont pas ouvertes (TerminalNews, « guide: »).
const NOTIFY := ["trial:moves", "trial:colors", "trial:fill", "trial:pressure", "trial:targets", "trial:dino",
	"trial:rain", "trial:freeze", "trial:anomaly", "trial:echo", "trial:lasers", "trial:flight", "trial:gas",
	"trial:stealth", "trial:flood", "boss"]
const IMAGE := Vector2(196, 98)


## Entrées dans l'ordre : [section (clé), identifiant] ; une section ouvre par [clé, ""].
static func entries() -> Array:
	var out := [["GUIDE_FIRST", ""]]
	for s in Tutorial.STEPS:
		out.append(["GUIDE_FIRST", "tuto:" + s])
	out.append(["GUIDE_TIPS", ""])
	for id in InfoTips.IDS:
		out.append(["GUIDE_TIPS", "tip:" + id])
	out.append(["GUIDE_TRIALS", ""])
	for k in TRIALS:
		out.append(["GUIDE_TRIALS", "trial:" + k])
	out.append(["GUIDE_BOSS", ""])
	out.append(["GUIDE_BOSS", "boss"])
	return out


static func seen(id: String) -> bool:
	if id.begins_with("tuto:"):
		return Tutorial.STEPS.find(id.substr(5)) < GameState.tutorial
	if id.begins_with("tip:"):
		return id.substr(4) in Settings.get_value("tips")
	return GameState.journal.has(id)


static func seen_count() -> int:
	return entries().filter(func(e): return not e[1].is_empty() and seen(e[1])).size()


## Titre d'une carte, sans en construire l'image.
static func title(t: Node, id: String) -> String:
	if id.begins_with("tuto:"):
		var step := id.substr(5)
		match step:
			"EARN":
				return t.tr("TUTO_EARN") % UiKit.money(TutorialSteps.cost())
			"STORE":
				return t.tr("TUTO_STORE") % TutorialSteps.frags_text()
		return t.tr("TUTO_" + step)
	if id.begins_with("tip:"):
		return t.tr("TIP_" + id.substr(4).to_upper())
	if id.begins_with("trial:"):
		return t.tr("TRIAL_NAME_" + id.substr(6).to_upper())
	return t.tr("GUIDE_BOSS")


## Le titre, sans ses icônes ({bill}, {ore:m}).
static func plain(t: Node, id: String) -> String:
	var re := RegEx.create_from_string("\\{[^}]*\\}")
	return re.sub(title(t, id), "", true).strip_edges()


## Nom court dans le fil d'Ariane.
static func short(t: Node, id: String) -> String:
	return plain(t, id).to_upper()


static func card(t: Terminal, id: String) -> Dictionary:
	var w := t.world
	if id.begins_with("tuto:"):
		return TutorialSteps.card(w, id.substr(5))
	if id.begins_with("tip:"):
		return InfoTips.card(w, id.substr(4))
	if id.begins_with("trial:"):
		var k := id.substr(6)
		var text := t.tr("GUIDE_TRIAL_" + k.to_upper())
		if k == "fill":  # la part à déposer vient de balance.json
			text = text % roundi(float(Economy.data.trials.fill.share) * 100.0)
		return InfoPanel.card(title(t, id), text, TrialArt.new(k))
	return InfoPanel.card(title(t, id), t.tr("GUIDE_BOSS_TEXT"), InfoTips.board(w))


static func build(t: Terminal) -> void:
	var list := entries()
	var pend := TerminalNews.pending(["guide:"])
	var pick := t.sub
	if pick.is_empty() or not seen(pick):  # par défaut, la première fiche nouvelle, sinon la dernière lue, la première vue
		var first := list.filter(func(e): return not e[1].is_empty() and "guide:" + e[1] in pend)
		if first.is_empty() and seen(GameState.guide) and list.any(func(e): return e[1] == GameState.guide):
			first = [["", GameState.guide]]
		if first.is_empty():
			first = list.filter(func(e): return not e[1].is_empty() and seen(e[1]))
		pick = first[0][1] if not first.is_empty() else ""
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
	for e in list:
		if e[1].is_empty():
			UiKit.label(names, t.tr(e[0]).to_upper(), 9, Color(1, 0.85, 0.45))
			continue
		var open := seen(e[1])
		var b := Button.new()
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.disabled = not open
		names.add_child(b)
		if open:
			b.text = " " + plain(t, e[1])
			b.set_meta("guide", e[1])
			buttons[e[1]] = b
			b.pressed.connect(func() -> void:  # la fiche change à droite ; la liste garde sa position
				t.sub = e[1]
				GameState.guide = e[1]
				for k in buttons:
					_mark(buttons[k], k == e[1])
				_read(t, right, e[1]))
			t.describe(b, t.tr("GUIDE_OPEN"))
			if "guide:" + e[1] in pend:
				var dot := NotifDot.on(b, 3.0)
				dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)  # au bout de la ligne
				dot.position.x -= 4
		else:
			b.custom_minimum_size.y = 16
			Scramble.make(b, title(t, e[1])).position = Vector2(6, 2)
			t.describe(b, t.tr("GUIDE_UNSEEN"))
	if pick.is_empty():
		return
	_mark(buttons[pick], true)
	TerminalKit.keep(t, names, "guide", buttons[pick])
	GameState.guide = pick
	_read(t, right, pick)


## Carte choisie dans la liste : plus claire.
static func _mark(b: Button, on: bool) -> void:
	b.modulate = Color(1.25, 1.25, 1.25) if on else Color(1, 1, 1, 0.75)


## Fiche à droite : l'image, puis le titre et le texte (qui défilent s'ils sont longs).
static func _read(t: Terminal, right: Control, id: String) -> void:
	for c in right.get_children():
		c.free()
	if id in NOTIFY and GameState.journal.see("guide:" + id):  # lue : sa pastille s'en va
		for b in t.content.find_children("*", "Button", true, false):
			if b.has_meta("guide") and b.get_meta("guide") == id:
				for d in b.get_children():
					if d is NotifDot:
						d.queue_free()
		t.refresh_alert()
		GameState.save_game()
	var c := card(t, id)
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
