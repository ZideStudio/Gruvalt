class_name TerminalKit
extends RefCounted
## Briques des pages du terminal (Terminal) : lignes de texte, bloc d'état, titre, bouton d'achat au prix rougi s'il
## manque quelque chose, grandes cases (accueil, registre), onglets à icône (Cosmétiques, Archives), listes qui
## défilent (et leur défilement retenu), texte brouillé de ce qui n'est pas trouvé.

const LOCKED := Color(0.45, 0.45, 0.5)
const TAB_TEXT := 8  ## taille du nom des onglets : une rangée tient sur une ligne
const GAP := 10  ## au-dessus d'un titre qui n'ouvre pas sa colonne : les sections ne se collent pas
## Couleurs de l'écran, selon le skin de la salle (SkinPalettes.SCREENS) : posées par use() avant chaque page.
static var PANEL := Color(0.01, 0.04, 0.22)
static var EDGE := Color(0.6, 0.8, 1, 0.5)
static var DIM := Color(0.6, 0.75, 1, 0.55)
static var LINE := Color(0.6, 0.8, 1)
static var BUTTON := Color(0.08, 0.2, 0.62)
static var TEXT := Color(0.85, 0.92, 1)


static func use(skin: String) -> void:
	var p := SkinPalettes.screen(skin)
	PANEL = p.panel
	LINE = p.line
	EDGE = Color(p.line, 0.5)
	DIM = Color(p.text.lerp(p.line, 0.5), 0.55)
	BUTTON = p.button
	TEXT = p.text


## Ligne de texte (dans content, ou parent) ; « {bill} » et « {ore:m} » y deviennent des icônes (rich).
static func line(t: Terminal, text: String, parent: Control = null) -> Control:
	parent = parent if parent else t.body
	if "{" in text:
		return UiKit.rich(parent, text, Terminal.ICON)
	var l := Label.new()
	l.text = text
	parent.add_child(l)
	return l


## Ligne du bloc d'état, encadré sous le titre : ce qu'aucun achat de l'onglet ne change, à part des achats.
static func state(t: Terminal, text: String) -> void:
	if t.state_box == null:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", box())
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # aussi large que son texte
		t.body.add_child(panel)
		t.state_box = VBoxContainer.new()
		t.state_box.add_theme_constant_override("separation", 0)
		panel.add_child(t.state_box)
	line(t, text, t.state_box)


## Cadre sombre au liseré clair des blocs du terminal.
static func box(bg = null, edge = null) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg if bg != null else PANEL
	s.border_color = edge if edge != null else EDGE
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


## Titre en Science Gothic ; précédé d'un écart GAP s'il suit déjà quelque chose dans sa colonne.
static func title(t: Terminal, text: String, parent: Control = null, px := 12) -> Label:
	var into: Control = parent if parent else t.body
	if into is VBoxContainer and into.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = GAP
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		into.add_child(gap)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiKit.TITLE_FONT)
	l.add_theme_font_size_override("font_size", px)
	into.add_child(l)
	return l


## Bouton d'achat (dans content, ou parent) ; can : vrai s'il est abordable, réévalué dès que l'argent ou les
## pépites changent. parts : le prix, part par part ([texte, Callable vrai s'il y en a assez]), jointes par « + ».
static func button(t: Terminal, parts: Array, fn: Callable, can: Callable, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = " "  # le prix passe dans une rangée posée sur le bouton, qui garde sa hauteur d'une ligne
	b.pressed.connect(fn)
	b.set_meta("can", can)
	b.disabled = not can.call()
	(parent if parent else t.body).add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in parts.size():
		if k > 0:
			UiKit.rich(row, "+", Terminal.ICON)
		var part := UiKit.rich(row, parts[k][0], Terminal.ICON)
		part.set_meta("ok", parts[k][1])
		t.checks.append(part)
		tint(part)
	b.custom_minimum_size.x = row.get_combined_minimum_size().x + 8  # aussi large que son texte
	return b


## Part d'un prix : son texte en rouge s'il en manque (argent, ou pépites de ce minerai dans le stockage) ; l'icône
## garde sa couleur, celle du minerai.
static func tint(part: Control) -> void:
	var c := Color.WHITE if part.get_meta("ok").call() else Color(1, 0.4, 0.35)
	for l in part.get_children():
		if l is Label:
			l.modulate = c


## Grande case cliquable : icône (ou pépite, kind "ore:m"), titre, sous-titre. Fermée : silhouette noire, titre
## brouillé, non cliquable. dot : pastille de notification.
static func tile(t: Terminal, parent: Control, kind: String, name: String, sub: String, open: bool, fn: Callable,
		desc: String, dot := false, icon_px := 44) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.disabled = not open
	if open:
		b.pressed.connect(fn)
	parent.add_child(b)
	t.describe(b, desc)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ore := kind.begins_with("ore:")
	var icon := UiKit.icon(col, "cube" if ore else kind, icon_px, TerminalOres.color(kind.substr(4)) if ore else Color.WHITE)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not open:
		icon.modulate = Color(0, 0, 0, 0.9)
	if dot:  # par-dessus l'icône, en haut à droite : bien en vue, sans place réservée
		NotifDot.on(icon, 4.0)
	if open:
		var l := Label.new()
		l.text = name
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(l)
	else:
		Scramble.make(col, name).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not sub.is_empty():
		var s := Label.new()
		s.text = sub
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.modulate = DIM if open else LOCKED
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(s)
	return b


## Onglet d'une rangée : icône à gauche, nom en petit à droite. Fermé : silhouette noire, nom brouillé, sans effet ;
## on : celui affiché ; dot : du nouveau l'y attend.
static func tab(t: Terminal, row: Control, kind: String, name: String, open: bool, on: bool, dot: bool, fn: Callable,
		desc: String) -> void:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not open
	b.modulate = Color(1, 1, 1, 1.0 if on else 0.6) if open else LOCKED
	if open:
		b.pressed.connect(fn)
	row.add_child(b)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 2)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var icon := Icon.new(kind)
	icon.custom_minimum_size = Vector2(16, 16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not open:
		icon.modulate = Color(0, 0, 0, 0.9)
	line.add_child(icon)
	if open:
		var l := Label.new()
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # mesuré aussitôt, et « MARKET » est aussi une clé
		l.text = name
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", UiKit.size(TAB_TEXT))
		line.add_child(l)
	else:
		Scramble.make(line, name, TAB_TEXT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(line.get_combined_minimum_size().x + 4, 26)  # un nom long prend sa place aux courts
	if dot and not on:
		NotifDot.on(b)
	t.describe(b, desc)


## Colonne qui défile (barre fine à droite, molette en vue écran) ; la renvoie pour qu'on la remplisse.
static func scroller(parent: Control, separation := 1) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", separation)
	sc.add_child(col)
	return col


## Retient le défilement de la liste col (scroller) sous key, dans Terminal.scrolls : rendu quand la page se refait
## (argent, mission qui avance), oublié en changeant de page (Terminal.go). show : contrôle à montrer, centré à la
## première ouverture, sinon rendu visible sans bouger la liste s'il l'est déjà.
static func keep(t: Terminal, col: Control, key: String, show: Control = null) -> void:
	var ref: WeakRef = weakref(col.get_parent())  # la page a pu être refaite entre-temps
	col.get_tree().create_timer(0.0).timeout.connect(func() -> void:  # une fois la page mise en page
		var sc: ScrollContainer = ref.get_ref()
		if not sc:
			return
		if t.scrolls.has(key):
			sc.scroll_vertical = int(t.scrolls[key])
			if show:
				sc.ensure_control_visible(show)
		elif show:
			var at := show.global_position.y - col.global_position.y
			sc.scroll_vertical = int(at - (sc.size.y - show.size.y) / 2.0)
		t.scrolls[key] = sc.scroll_vertical
		sc.get_v_scroll_bar().value_changed.connect(func(v: float) -> void: t.scrolls[key] = v))


## Thème de l'écran aux couleurs du skin de la salle : barres de défilement fines, aux couleurs.
static func theme(skin: String) -> Theme:
	var p := SkinPalettes.screen(skin)
	var th := ScreenUI.make_theme(10, p.button, p.line, p.text)
	for part in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
		var s := box(Color(p.line, 0.12) if part == "scroll" else Color(p.line, 0.7 if part == "grabber" else 1.0), Color(0, 0, 0, 0))
		for side in ["left", "right", "top", "bottom"]:
			s.set("content_margin_" + side, 2)
		th.set_stylebox(part, "VScrollBar", s)
		th.set_stylebox(part, "HScrollBar", s)
	return th
