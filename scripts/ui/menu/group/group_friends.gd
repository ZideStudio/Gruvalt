class_name GroupFriends
extends RefCounted
## Colonne de droite de la page Multijoueur (MenuGroup) : nos amis Steam à inviter, dans une liste qui défile. D'abord
## ceux qui jouent (titre de leur Ascension et étage, lus dans leur présence Steam : NetPeople.friend), puis ceux en
## ligne, puis, estompés et sans bouton, ceux hors ligne ; ceux déjà dans la partie n'y sont pas. Avatar, pseudo,
## « Inviter » (seul : la partie se crée d'abord, Net.invite). Étoile des favoris sur l'avatar (NetGames : leur
## partie rejointe d'abord). En bas, hors de la liste, l'aide des favoris et la fenêtre d'invitation de Steam.

const MAX := 40  ## amis montrés au plus
const STAR := Color(1.0, 0.8, 0.25)  ## étoile d'un favori
const CORNER := 9  ## côté de l'étoile posée sur le coin de l'avatar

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
	rows.get_parent().add_theme_constant_override("margin_top", 4)  # l'étoile du premier déborde de sa ligne
	var list := shown()
	for f in list:
		var r := MenuGroup.row(rows)
		_star(m, NetAvatars.make(r, f[0], f[1], 18), f[0])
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
	var hint := HBoxContainer.new()
	hint.add_theme_constant_override("separation", 4)
	c.add_child(hint)
	UiKit.icon(hint, "star", CORNER, UiKit.DIM).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	MenuGroup.text(hint, m.tr("NET_FAV_HINT"), UiKit.DIM, MenuGroup.SMALL).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Net.in_group():
		MenuGroup.cmd(c, m.tr("NET_STEAM_INVITE"), Net.invite_dialog, MenuGroup.SMALL)


## Étoile d'un ami sur son avatar : au survol, en grand sur l'image voilée (vide, ou pleine s'il est favori), un clic
## la remplit ou la vide ; hors survol, seul un favori la garde, petite, centrée sur le coin haut droit de l'image.
static func _star(m: PauseMenu, avatar: Control, id: int) -> void:
	var b := TextureButton.new()  # sans texte ni cadre : ni taille minimale, ni style à effacer
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("no_zoom", true)
	avatar.add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.55)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var i := Icon.new("star", STAR)
	b.add_child(i)
	var px := avatar.custom_minimum_size.x
	var show := func(over: bool) -> void:
		var fav := NetGames.favorite(id)
		i.kind = "star_full" if fav else "star"
		i.color = STAR if fav else UiKit.TEXT
		i.visible = over or fav
		veil.visible = over
		var k := px - 4.0 if over else float(CORNER)
		i.size = Vector2(k, k)
		i.position = Vector2(2, 2) if over else Vector2(px - k / 2.0, -k / 2.0)
		i.queue_redraw()
	show.call(false)
	b.mouse_entered.connect(show.bind(true))
	b.mouse_exited.connect(show.bind(false))
	b.pressed.connect(func() -> void:
		NetGames.set_favorite(id, not NetGames.favorite(id))
		show.call(true))
	MenuTip.attach(m, b, func() -> String: return m.tr("NET_FAV_OFF" if NetGames.favorite(id) else "NET_FAV_ON"))
