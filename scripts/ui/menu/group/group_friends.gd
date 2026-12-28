class_name GroupFriends
extends RefCounted
## Colonne de droite de la page Multijoueur (MenuGroup) : nos amis Steam à inviter, dans une liste qui défile. D'abord
## ceux qui jouent (titre de leur Ascension et étage, lus dans leur présence Steam : NetPeople.friend), puis ceux en
## ligne, puis, estompés et sans bouton, ceux hors ligne ; ceux déjà dans la partie n'y sont pas. Avatar, pseudo,
## « Inviter » (seul : la partie se crée d'abord, Net.invite). En bas, la fenêtre d'invitation de Steam.

const MAX := 40  ## amis montrés au plus

static var _invited := {}  ## amis déjà invités (id -> vrai), le temps de la session


## Amis montrés, dans l'ordre : [id, pseudo, en ligne, joue], ceux qui jouent d'abord.
static func shown() -> Array:
	var playing := []
	var online := []
	var off := []
	var here := Net.members()
	for f in Net.friends():
		if f[0] in here:
			continue
		if not f[2]:
			off.append([f[0], f[1], false, false])
		elif NetPeople.friend(f[0]).is_empty():
			online.append([f[0], f[1], true, false])
		else:
			playing.append([f[0], f[1], true, true])
	return (playing + online + off).slice(0, MAX)


static func build(m: PauseMenu, body: HBoxContainer) -> void:
	var c := MenuGroup.card(body, m.tr("NET_INVITE_FRIENDS"), MenuGroup.SIDE)
	var rows := MenuGroup.list(m, c, "friends")
	var list := shown()
	for f in list:
		var r := MenuGroup.row(rows)
		NetAvatars.make(r, f[0], f[1], 18)
		var sub := NetPeople.status(NetPeople.friend(f[0])) if f[3] else m.tr("NET_ONLINE" if f[2] else "NET_OFFLINE")
		MenuGroup.name_block(r, f[1], sub, UiKit.ACCENT if f[3] else UiKit.DIM)
		if not f[2]:
			r.modulate.a = 0.5
		elif _invited.has(f[0]):
			UiKit.label(r, m.tr("NET_INVITED"), MenuGroup.SMALL, UiKit.DIM)
		else:
			var invite := func() -> void:
				if Net.invite(f[0]):
					_invited[f[0]] = true
				m._go("group")
			MenuGroup.cmd(r, m.tr("NET_INVITE"), invite)
	if list.is_empty():
		MenuGroup.text(rows, m.tr("NET_NO_FRIENDS"), UiKit.DIM)
	if Net.in_group():
		MenuGroup.cmd(c, m.tr("NET_STEAM_INVITE"), Net.invite_dialog, MenuGroup.SMALL)
