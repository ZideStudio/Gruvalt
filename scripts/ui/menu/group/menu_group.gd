class_name MenuGroup
extends RefCounted
## Page Multijoueur du menu (PauseMenu). En haut, notre profil et notre couleur d'hologramme (GroupProfile) ; au
## milieu, seul : « Rejoindre » et « Héberger » (avec le mode de jeu), en partie : les modes de jeu (GroupModes) et la
## partie : ses joueurs, les autres parties des amis, Quitter (GroupLobby, GroupMembers, GroupGames) ; à droite, les
## amis à inviter (GroupFriends) ;
## en bas, Retour et les réglages rapides (GroupQuick). Une partie à la fois ; chacun joue sa propre sauvegarde. La
## page ne se refait que si ce qu'elle montre change (signature) : ses défilements, la modale et la palette ouvertes
## sont gardés ici et rouverts.

const TITLE := 11  ## titre d'une carte
const TEXT := 10  ## textes
const SMALL := 9  ## sous-titres (étage, état)
const REFRESH := 3.0  ## s : amis et parties ouvertes relus
const SIDE := 150.0  ## colonne des amis

static var confirm := {}  ## modale ouverte : {kind: kick, ban, host ; id}
static var palette := -1  ## favorite dont la palette est ouverte (0 à 2), -1 : aucune
static var scroll := {}  ## liste -> défilement
static var _sig := ""


## Refait la page ouverte quand ce qu'elle montre change.
static func watch(m: PauseMenu) -> void:
	var redo := func() -> void:
		if m.is_open and m.page == "group" and signature(m) != _sig:
			m._go("group")
	Net.group_changed.connect(redo)
	Net.members_changed.connect(redo)
	Net.member_info_changed.connect(func(_id: int) -> void: redo.call())
	Net.invited.connect(func(_id: int) -> void: redo.call())
	var timer := Timer.new()
	timer.wait_time = REFRESH
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.timeout.connect(redo)
	m.add_child(timer)
	timer.start()


## Tout ce que la page affiche, en texte : sans changement, rien à refaire (l'argent des autres ne s'y voit pas).
static func signature(m: PauseMenu) -> String:
	var bits := [Net.online(), Net.pending, Net.in_group(), Net.host(), Net.is_open(), Net.error, Net.my_name(),
		Settings.get_value("holo_colors"), NetColors.holders(), Net.invites, _games()]
	for id in Net.members():
		bits.append([id, Net.name_of(id), NetPeople.where(id), NetColors.index_of(id), Net.guard.muted(id),
			m.world.holos.hidden.has(id)])
	for f in GroupFriends.shown():
		bits.append([f[0], f[1], f[2], NetPeople.friend(f[0])])
	return str(bits)


## Parties des amis, sans leurs favoris : une étoile cochée ne refait pas la page sous la souris.
static func _games() -> Array:
	var out := Net.open_games().map(func(g: Array) -> Array: return g.slice(0, 3))
	out.sort()
	return out


static func build(m: PauseMenu, parent: Control) -> void:
	_sig = signature(m)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	parent.add_child(page)
	GroupProfile.build(m, page)
	UiKit.rule(page)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	page.add_child(body)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 6)
	body.add_child(center)
	GroupLobby.build(m, center)
	GroupFriends.build(m, body)
	if not Net.error.is_empty():  # sous les deux colonnes : les cartes gardent la même hauteur
		text(page, m.tr(Net.error), MenuSettings.CONFLICT)
	UiKit.rule(page)
	GroupQuick.build(m, page)
	if not confirm.is_empty():
		GroupMembers.reopen(m)
	if palette >= 0:
		m.get_tree().process_frame.connect(func() -> void: GroupProfile.open_palette(m, palette), CONNECT_ONE_SHOT)


## Carte : cadre discret à angles vifs, titre (aside : plus petit, à sa droite) ; renvoie la colonne où ranger son
## contenu.
static func card(parent: Control, title: String, width := 0.0, aside := "") -> VBoxContainer:
	var c := PanelContainer.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if width > 0.0:
		c.custom_minimum_size.x = width
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := UiKit.flat(Color(0, 0, 0, 0.4), 0, Color(1, 1, 1, 0.14))
	style.set_border_width_all(1)
	style.set_content_margin_all(7)
	c.add_theme_stylebox_override("panel", style)
	parent.add_child(c)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	c.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	UiKit.label(head, title.to_upper(), TITLE, UiKit.ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not aside.is_empty():
		UiKit.label(head, aside, SMALL, UiKit.DIM)
	return box


## Liste qui défile (sa position gardée d'une reconstruction à l'autre sous key) ; renvoie la colonne des lignes.
static func list(m: PauseMenu, parent: Control, key: String) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	var gap := MarginContainer.new()  # écart entre les lignes et la barre de défilement
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.add_theme_constant_override("margin_right", 8)
	s.add_child(gap)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 3)
	gap.add_child(rows)
	m.get_tree().process_frame.connect(func() -> void:
		if is_instance_valid(s):
			s.scroll_vertical = scroll.get(key, 0), CONNECT_ONE_SHOT)
	s.get_v_scroll_bar().value_changed.connect(func(v: float) -> void: scroll[key] = int(v))
	return rows


## Commande d'une carte : cliquable, sans grossir au survol.
static func cmd(parent: Control, label: String, fn: Callable, font := TEXT) -> Button:
	var b := PauseMenu.item(parent, label, fn, font)
	b.set_meta("no_zoom", true)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## Texte simple, renvoyé à la ligne ; ceux venus d'ailleurs (pseudos) passent déjà par SafeText.
static func text(parent: Control, s: String, color := UiKit.TEXT, font := TEXT) -> Label:
	var l := UiKit.label(parent, s, font, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Nom sur une ligne, coupé d'une ellipse s'il manque de place ; sous lui, plus petit, sub (s'il y en a).
static func name_block(parent: Control, title: String, sub: String, sub_color := UiKit.DIM) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", -3)
	parent.add_child(col)
	for part in [[title, TEXT, UiKit.TEXT], [sub, SMALL, sub_color]]:
		if part[0].is_empty():
			continue
		var l := UiKit.label(col, part[0], part[1], part[2])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size.x = 20
	return col


## Ligne d'une liste : hauteur fixe, éléments centrés.
static func row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.custom_minimum_size.y = 22
	r.add_theme_constant_override("separation", 5)
	parent.add_child(r)
	return r
