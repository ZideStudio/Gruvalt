class_name SkinCard
extends RefCounted
## Carte d'un skin à la page Cosmétiques (TerminalCosmetics) : aperçu (SkinArt), nom, « ÉQUIPÉ ». Un clic équipe un skin
## à nous. Saisonnier jamais gagné : aperçu en silhouette noire, nom brouillé. DLC pas encore à nous : cadre et nom
## dorés, cadenas ; possédé, carte comme les autres.

const GOLD := Color(1, 0.78, 0.25)
const SIZE := Vector2(0, 74)


static func make(t: Terminal, parent: Control, slot: String, s: Dictionary, dot: bool) -> Button:
	var id: String = s.id
	var mine := Cosmetics.usable(slot, id)
	var worn := Cosmetics.worn(slot) == id
	var dlc: bool = s.get("dlc", false) and not mine  # doré tant qu'il est à vendre
	var hidden := s.has("season") and not mine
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
	var art := SkinArt.new(slot, id)
	art.custom_minimum_size = Vector2(56, 40)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(art)
	if hidden:
		art.modulate = Color(0, 0, 0, 0.9)
	if dlc:
		art.modulate = Color(0.55, 0.55, 0.6)
		var lock := Icon.new("lock", GOLD)
		lock.custom_minimum_size = Vector2(14, 14)
		art.add_child(lock)
		lock.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	if dot:
		NotifDot.on(art, 4.0)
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
		col.add_child(l)
	var tag := Label.new()
	tag.text = t.tr("COS_EQUIPPED") if worn else ("DLC" if dlc else "")
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.modulate = TerminalKit.LINE if worn else Color(GOLD, 0.8)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_font_size_override("font_size", UiKit.size(8))
	col.add_child(tag)
	var own := "SKIN_%s_%s_DESC" % [slot.to_upper(), id.to_upper()]  # description propre à l'onglet, s'il en a une
	var desc := t.tr("COS_SEASON_LOCKED") if hidden else (t.tr(own) if t.tr(own) != own else t.tr("SKIN_%s_DESC" % id.to_upper()))
	if dlc:
		desc = t.tr("COS_DLC_LOCKED")
	elif mine and not worn:
		desc += " · " + t.tr("COS_EQUIP_DESC")
	t.describe(b, desc)
	return b
