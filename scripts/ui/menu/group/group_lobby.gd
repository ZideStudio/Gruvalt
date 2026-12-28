class_name GroupLobby
extends RefCounted
## Milieu de la page Multijoueur (MenuGroup). Seul : « Rejoindre » (invitations reçues, la plus récente d'abord, puis
## parties ouvertes de nos amis ; Steam fait le reste) et « Héberger » (créer une partie, ouverte aux amis selon le
## réglage rapide), sous le bloc du mode de jeu (GroupModes). En partie : les modes de jeu (GroupModes), puis la
## carte « Partie » (joueurs / places dans son titre) : ses joueurs, les autres parties de nos amis et Quitter
## (GroupMembers). Sans Steam, ou en attente : une carte d'état.


static func build(m: PauseMenu, center: VBoxContainer) -> void:
	var cards := HBoxContainer.new()
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 8)
	center.add_child(cards)
	if not Net.online():
		var c := MenuGroup.card(cards, m.tr("MULTIPLAYER"))
		MenuGroup.text(c, m.tr("NET_NO_STEAM"))
		MenuGroup.text(c, m.tr("NET_NO_STEAM_HELP"), UiKit.DIM)
	elif Net.pending:
		MenuGroup.text(MenuGroup.card(cards, m.tr("MULTIPLAYER")), m.tr("NET_WAIT"))
	elif Net.in_group():
		GroupModes.column(m, cards)
		GroupMembers.build(m, MenuGroup.card(cards, m.tr("NET_GAME"), 0.0, "%d/%d" % [Net.members().size(), Seating.MAX]))
	else:
		_join(m, MenuGroup.card(cards, m.tr("NET_JOIN_TITLE")))
		_host(m, MenuGroup.card(cards, m.tr("NET_HOST")))


static func _join(m: PauseMenu, c: VBoxContainer) -> void:
	var rows := MenuGroup.list(m, c, "join")
	var lobbies := Net.invites.keys()
	lobbies.reverse()
	var shown := {}
	for lobby in lobbies:
		shown[lobby] = true
		_offer(m, rows, Net.invites[lobby], m.tr("NET_INVITES_YOU_SHORT"), lobby)
	for g in Net.open_games():
		if not shown.has(g[1]):
			shown[g[1]] = true
			_offer(m, rows, g[0], m.tr("NET_OPEN_GAME_SHORT"), g[1])
	if shown.is_empty():
		MenuGroup.text(rows, m.tr("NET_NO_INVITE"), UiKit.DIM)
		MenuGroup.text(rows, m.tr("NET_JOIN_HELP"), UiKit.DIM, MenuGroup.SMALL)


## Une partie qu'on peut rejoindre : avatar et pseudo de qui l'offre, ce que c'est, « Rejoindre ».
static func _offer(m: PauseMenu, rows: VBoxContainer, who: int, what: String, lobby: int) -> void:
	var r := MenuGroup.row(rows)
	var name := Net.name_of(who)
	NetAvatars.make(r, who, name, 16)
	MenuGroup.name_block(r, name, what, UiKit.DIM)
	PauseMenu._tint(MenuGroup.cmd(r, m.tr("NET_JOIN"), Net.join_group.bind(lobby)), MenuMain.PLAY, MenuMain.PLAY_HOVER)


static func _host(m: PauseMenu, c: VBoxContainer) -> void:
	GroupModes.block(m, c, GroupModes.LIVE).custom_minimum_size.y = GroupModes.HOST_H
	MenuGroup.text(c, m.tr("MODE_HOST_HINT"))
	MenuGroup.text(c, m.tr("NET_HOST_INFO"), UiKit.DIM)
	var open: bool = Settings.get_value("friends_open")
	MenuGroup.text(c, m.tr("NET_OPEN") % m.tr("NET_YES" if open else "NET_NO"), UiKit.DIM, MenuGroup.SMALL)
	c.add_child(PauseMenu._push())
	var create := func() -> void: Net.create_group(Settings.get_value("friends_open"))
	PauseMenu._tint(PauseMenu.item(c, m.tr("NET_CREATE"), create, MenuGroup.TITLE + 3), MenuMain.PLAY, MenuMain.PLAY_HOVER)

