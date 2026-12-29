class_name SkinCard
extends RefCounted
## Carte d'un skin à la page Cosmétiques (TerminalCosmetics) : aperçu (SkinArt), nom, « ÉQUIPÉ ». Un clic équipe un skin
## à nous. Saisonnier jamais gagné : aperçu en silhouette noire, nom brouillé. Gagné à un boss (unlock) pas encore
## battu : aperçu sombre, nom gris, « accréditation insuffisante » (ou, dans la bonne phase, l'étage du boss) ; skin de
## prestige pas encore à nous : de même. DLC pas encore à nous : cadre et nom dorés, cadenas ; possédé, carte comme les
## autres. Animation de déploiement : aperçu jamais assombri ni masqué (cadenas en coin), joué au survol (DeployArt),
## même pas encore à nous. Étoile des favoris en haut à gauche, au survol d'un skin à nous, et toujours là une fois
## cochée. Carte « Aléatoire » (Cosmetics.RANDOM) : un dé.

const GOLD := Color(1, 0.78, 0.25)
const SIZE := Vector2(0, 74)


static func make(t: Terminal, parent: Control, slot: String, s: Dictionary, dot: bool) -> Button:
	var id: String = s.id
	var mine := Cosmetics.usable(slot, id)
	var worn := Cosmetics.chosen(slot) == id
	var dlc: bool = s.get("dlc", false) and not mine  # doré tant qu'il est à vendre
	var hidden := s.has("season") and not mine
	var earn: Array = s.get("unlock", [])  # [phase, étage du boss qui le donne]
	var locked: bool = (not earn.is_empty() or s.get("prestige", false)) and not mine
	var here := locked and not earn.is_empty() and GameState.phase == int(earn[0])  # bonne phase : l'étage du boss s'affiche
	var b := Button.new()
	b.custom_minimum_size = SIZE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not mine
	var edge := GOLD if dlc else (TerminalKit.LINE if worn else TerminalKit.EDGE)
	var normal := TerminalKit.box(TerminalKit.BUTTON if worn else TerminalKit.PANEL, edge)
	normal.set_border_width_all(2 if worn or dlc else 1)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = TerminalKit.BUTTON.lightened(0.15)
	for state in ["normal", "disabled"]:
		b.add_theme_stylebox_override(state, normal)
	for state in ["hover", "pressed"]:
		b.add_theme_stylebox_override(state, hover if mine else normal)
	if mine and not worn:
		b.pressed.connect(func() -> void:
			Cosmetics.equip(slot, id)
			t.world.sfx.ui("upgrade", -12.0))
	parent.add_child(b)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var anim := slot.ends_with("_deploy")
	var dice := id == Cosmetics.RANDOM
	var art: Control = Icon.new("random") if dice else (DeployArt.new(slot, id) if anim else SkinArt.new(slot, id))
	art.custom_minimum_size = Vector2(56, 40)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(art)
	if anim and not dice:
		b.mouse_entered.connect(art.hover.bind(true))
		b.mouse_exited.connect(art.hover.bind(false))
	elif hidden:
		art.modulate = Color(0, 0, 0, 0.9)
	elif locked:
		art.modulate = Color(0.12, 0.12, 0.14, 0.9)
	if dlc:
		if not anim:
			art.modulate = Color(0.55, 0.55, 0.6)
		var lock := Icon.new("lock", GOLD)
		lock.custom_minimum_size = Vector2(14, 14) if not anim else Vector2(10, 10)
		art.add_child(lock)
		lock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if anim else Control.PRESET_CENTER)
	if dot:
		t.news.dot(b, art, "cos:%s:%s" % [slot, id], 4.0)
	var name := t.tr("SKIN_" + id.to_upper()).to_upper()
	if hidden:
		Scramble.make(col, name).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	else:
		var l := Label.new()
		l.text = name
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if dlc:
			l.modulate = GOLD
		elif locked:
			l.modulate = Color(0.55, 0.55, 0.6)
		col.add_child(l)
	var tag := Label.new()
	tag.text = t.tr("COS_EQUIPPED") if worn else ("DLC" if dlc else "")
	if locked:
		tag.text = t.tr("COS_UNLOCK_AT") % int(earn[1]) if here else t.tr("COS_CLEARANCE")
		tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.modulate = TerminalKit.LINE if worn else (Color(0.62, 0.62, 0.68) if locked else Color(GOLD, 0.8))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_font_size_override("font_size", UiKit.size(7 if locked else 8))
	col.add_child(tag)
	if mine and not dice:
		_star(t, b, slot, id)
	var own := "SKIN_%s_%s_DESC" % [slot.to_upper(), id.to_upper()]  # description propre à l'onglet, s'il en a une
	var desc := t.tr("COS_SEASON_LOCKED") if hidden else (t.tr(own) if t.tr(own) != own else t.tr("SKIN_%s_DESC" % id.to_upper()))
	if dlc:
		desc = t.tr("COS_DLC_LOCKED")
	elif locked:
		desc = t.tr("COS_UNLOCK_DESC") % int(earn[1]) if here else t.tr("COS_CLEARANCE")
	elif mine and not worn:
		desc += " · " + t.tr("COS_EQUIP_DESC")
	t.describe(b, desc)
	return b


## Étoile des favoris : visible au survol de la carte (ou d'elle-même), ou cochée. Rien à refaire : la page reste telle quelle.
static func _star(t: Terminal, card: Button, slot: String, id: String) -> void:
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size = Vector2(16, 16)
	b.focus_mode = Control.FOCUS_NONE
	card.add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	b.position = Vector2(3, 3)
	var icon := Icon.new("star", Color(0.85, 0.9, 1))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Effacée par sa transparence, jamais cachée : la carte perd le survol en passant sur l'étoile (qui le prend), et
	# une étoile cachée le rendrait à la carte aussitôt, d'où un clignotement et un clic impossible.
	var show := func(over: bool) -> void:
		var on := Cosmetics.is_fav(slot, id)
		icon.kind = "star_full" if on else "star"
		icon.queue_redraw()
		b.modulate.a = 1.0 if on or over else 0.0
		b.set_meta("desc", t.tr("COS_UNFAV" if on else "COS_FAV"))
	for c in [card, b]:
		c.mouse_entered.connect(show.bind(true))
		c.mouse_exited.connect(show.bind(false))
	b.pressed.connect(func() -> void:
		Cosmetics.toggle_fav(slot, id)
		t.world.sfx.ui("click", -10.0)
		show.call(true))
	t.describe(b, "")
	show.call(false)
