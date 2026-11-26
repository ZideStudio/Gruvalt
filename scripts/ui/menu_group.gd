class_name MenuGroup
extends RefCounted
## Page Multijoueur du menu (PauseMenu), en cartes, avec peu de texte. Seul : « Héberger » (créer une partie, sur
## invitation) et « Rejoindre » (invitations reçues ; Steam fait le reste : invitation acceptée, ou « Rejoindre la
## partie » si elle est ouverte). En groupe : « Partie » (hôte, nombre de joueurs, ouverte aux amis ou non, fermer ou
## quitter), « Joueurs » (ordre des places, étage et phase, sourdine ; exclusion pour l'hôte, en deux clics) et
## « Inviter » (amis Steam en ligne). Une partie à la fois : pour en rejoindre une autre, quitter d'abord la sienne.
## Chacun joue sa propre sauvegarde. La page se refait à chaque changement du groupe (Net).

const CARD := 186.0  ## largeur d'une carte
const TITLE := 11  ## titre d'une carte
const TEXT := 10  ## textes
const CMD := 10  ## commandes
const REFRESH := 3.0  ## s : seul, la page se refait (parties ouvertes de nos amis)
const FRIENDS := 6  ## amis proposés à l'invitation

static var _kick := 0  ## joueur dont l'exclusion attend son second clic
static var _promote := 0  ## joueur à qui céder la place d'hôte, au second clic
static var _closing := false  ## « Fermer pour tous » attend son second clic
static var _invited := {}  ## amis déjà invités (id -> vrai), le temps de la session


## Refait la page ouverte à chaque changement du groupe.
static func watch(m: PauseMenu) -> void:
	var redo := func() -> void:
		if m.is_open and m.page == "group":
			m._go("group")
	Net.group_changed.connect(redo)
	Net.members_changed.connect(redo)
	Net.member_info_changed.connect(func(_id: int) -> void: redo.call())
	Net.invited.connect(func(_id: int) -> void: redo.call())
	var timer := Timer.new()  # seul : les parties ouvertes de nos amis apparaissent sans rouvrir la page
	timer.wait_time = REFRESH
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.timeout.connect(func() -> void:
		if not Net.in_group():
			redo.call())
	m.add_child(timer)
	timer.start()


static func build(m: PauseMenu, parent: Control) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	parent.add_child(column)
	UiKit.title(column, m.tr("MULTIPLAYER"), 20)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 10)
	column.add_child(cards)
	if not Net.online():
		var c := _card(cards, m.tr("MULTIPLAYER"), CARD * 2)
		_text(c, m.tr("NET_NO_STEAM"))
		_text(c, m.tr("NET_NO_STEAM_HELP"), UiKit.DIM)
	elif Net.pending:
		_text(_card(cards, m.tr("MULTIPLAYER")), m.tr("NET_WAIT"))
	elif Net.in_group():
		_game(m, _card(cards, m.tr("NET_GAME"), 168.0))
		_members(m, _card(cards, m.tr("NET_MEMBERS"), 236.0))  # le plus large : actions sur chaque joueur
		_friends(m, _card(cards, m.tr("NET_INVITE_FRIENDS"), 160.0))
	else:
		var host := _card(cards, m.tr("NET_HOST"))
		_text(host, m.tr("NET_HOST_INFO"), UiKit.DIM)
		host.add_child(PauseMenu._push())
		PauseMenu._tint(PauseMenu.item(host, m.tr("NET_CREATE"), Net.create_group.bind(false), TITLE + 2),
			PauseMenu.PLAY, PauseMenu.PLAY_HOVER)
		_invites(m, _card(cards, m.tr("NET_JOIN_TITLE")))
	if not Net.error.is_empty():
		_text(column, m.tr(Net.error), MenuSettings.CONFLICT)
	_auto(m, column)
	column.add_child(PauseMenu._push())
	PauseMenu.item(column, m.tr("BACK"), m._go.bind("menu"), MenuSettings.TAB, true)  # en bas à gauche, comme partout


## Accès par défaut (NetAuto, au lancement) : rejoindre la partie ouverte d'un ami, sinon ouvrir la sienne aux amis.
static func _auto(m: PauseMenu, column: VBoxContainer) -> void:
	var on: bool = Settings.get_value("auto_multiplayer")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	UiKit.label(row, m.tr("AUTO_MULTIPLAYER"), TEXT)
	var b := _cmd(row, m.tr("NET_YES" if on else "NET_NO"), Settings.set_value.bind("auto_multiplayer", not on), CMD)
	b.add_theme_color_override("font_color", UiKit.ACCENT if on else UiKit.DIM)
	_text(column, m.tr("AUTO_MULTIPLAYER_HELP"), UiKit.DIM)


## Invitations reçues (la plus récente d'abord), puis parties ouvertes de nos amis.
static func _invites(m: PauseMenu, c: VBoxContainer) -> void:
	var lobbies := Net.invites.keys()
	lobbies.reverse()
	var shown := {}
	for lobby in lobbies:
		shown[lobby] = true
		var row := _row(c, m.tr("NET_INVITES_YOU") % Net.name_of(Net.invites[lobby]))
		_cmd(row, m.tr("NET_JOIN"), Net.join_group.bind(lobby), CMD)
	for g in Net.open_games():
		if not shown.has(g[1]):
			shown[g[1]] = true
			var row := _row(c, m.tr("NET_OPEN_GAME") % Net.name_of(g[0]))
			_cmd(row, m.tr("NET_JOIN"), Net.join_group.bind(g[1]), CMD)
	if shown.is_empty():
		_text(c, m.tr("NET_NO_INVITE"), UiKit.DIM)


static func _game(m: PauseMenu, c: VBoxContainer) -> void:
	var host := Net.host()
	_text(c, m.tr("NET_YOU_HOST") if host else m.tr("NET_HOSTED_BY") % Net.name_of(Net.link.owner()))
	_text(c, m.tr("NET_PLAYERS") % [Net.members().size(), Seating.MAX], UiKit.DIM)
	var open := m.tr("NET_OPEN") % m.tr("NET_YES" if Net.is_open() else "NET_NO")
	if host:
		_cmd(c, open, Net.set_open.bind(not Net.is_open()), CMD)
	else:
		_text(c, open, UiKit.DIM)
	c.add_child(PauseMenu._push())
	# Quitter : la partie continue sans nous (Steam donne la place d'hôte à un autre) ; fermer : pour tous (deux clics).
	PauseMenu._tint(_cmd(c, m.tr("NET_LEAVE"), Net.leave_group, CMD), PauseMenu.QUIT, PauseMenu.QUIT_HOVER)
	if host:
		var close := func() -> void:
			if _closing:
				_closing = false
				Net.close_group()
			else:
				_closing = true
			m._go("group")
		var shut := _cmd(c, m.tr("NET_CLOSE_SURE" if _closing else "NET_CLOSE"), close, CMD)
		PauseMenu._tint(shut, PauseMenu.QUIT, PauseMenu.QUIT_HOVER)


## Les joueurs, du plus avancé au moins avancé : pseudo, étage et phase ; sourdine ; pour l'hôte, céder sa place et
## exclure (deux clics chacun).
static func _members(m: PauseMenu, c: VBoxContainer) -> void:
	var host := Net.host()
	for id in NetPeople.ranking():
		var tag := m.tr("NET_YOU") if id == Net.me() else (m.tr("NET_HOST_TAG") if id == Net.link.owner() else "")
		var row := _row(c, Net.name_of(id) + ("  " + tag if not tag.is_empty() else ""))
		UiKit.label(row, NetPeople.where(id), CMD, UiKit.DIM)
		if id == Net.me():
			continue
		var muted := Net.guard.muted(id)
		_cmd(row, m.tr("NET_UNMUTE" if muted else "NET_MUTE"), Net.mute.bind(id, not muted), CMD)
		if host:
			var give := func() -> void:
				if _promote == id:
					_promote = 0
					Net.give_host(id)
				else:
					_promote = id
				m._go("group")
			_cmd(row, m.tr("NET_GIVE_HOST_SURE" if _promote == id else "NET_GIVE_HOST"), give, CMD)
			var ask := func() -> void:
				if _kick == id:
					_kick = 0
					Net.exclude(id)
				else:
					_kick = id
				m._go("group")
			var kick := _cmd(row, m.tr("NET_KICK_SURE" if _kick == id else "NET_KICK"), ask, CMD)
			PauseMenu._tint(kick, PauseMenu.QUIT, PauseMenu.QUIT_HOVER)


## Amis Steam en ligne, pas encore là : un clic les invite.
static func _friends(m: PauseMenu, c: VBoxContainer) -> void:
	var shown := 0
	for f in Net.friends():
		if shown == FRIENDS or not f[2] or f[0] in Net.members():
			continue
		shown += 1
		var row := _row(c, f[1])
		if _invited.has(f[0]):
			UiKit.label(row, m.tr("NET_INVITED"), CMD, UiKit.DIM)
			continue
		var invite := func() -> void:
			if Net.invite(f[0]):
				_invited[f[0]] = true
			m._go("group")
		_cmd(row, m.tr("NET_INVITE"), invite, CMD)
	if shown == 0:
		_text(c, m.tr("NET_NO_FRIENDS"), UiKit.DIM)
	c.add_child(PauseMenu._push())
	_cmd(c, m.tr("NET_STEAM_INVITE"), Net.invite_dialog, CMD)


## Commande d'une carte : cliquable, sans grossir au survol (seuls les titres cliquables le font).
static func _cmd(parent: Control, text: String, fn: Callable, font: int) -> Button:
	var b := PauseMenu.item(parent, text, fn, font)
	b.set_meta("no_zoom", true)
	return b


## Carte : cadre discret, titre ; renvoie la colonne où l'on range son contenu.
static func _card(parent: Control, title: String, width := CARD) -> VBoxContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(width, 120)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.4)
	style.border_color = Color(1, 1, 1, 0.14)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	UiKit.label(box, title.to_upper(), TITLE, UiKit.ACCENT)
	return box


## Ligne : un texte (pseudo, coupé s'il est trop long), puis ce qu'on y ajoute (actions).
static func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var l := UiKit.label(row, text, TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return row


## Texte simple, sur plusieurs lignes au besoin ; ceux venus d'ailleurs (pseudos) passent déjà par SafeText.
static func _text(parent: Control, text: String, color := UiKit.TEXT) -> Label:
	var l := UiKit.label(parent, text, TEXT, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
