class_name GroupMembers
extends RefCounted
## Joueurs de la partie en cours (page Multijoueur, MenuGroup), du plus avancé au moins avancé, dans une liste qui
## défile : avatar, couleur d'hologramme, pseudo (toi, hôte), titre et étage. À droite, des icônes, chacune avec son
## infobulle : masquer son hologramme et sourdine (pour soi, tout le monde) ; céder sa place d'hôte, exclure (il peut
## revenir) et bannir (jusqu'au prochain changement d'hôte) pour l'hôte, après une modale de confirmation (MenuModal).

const ICON := 16  ## côté d'un bouton d'icône
const DANGER := Color(1.0, 0.45, 0.4)


static func build(m: PauseMenu, c: VBoxContainer) -> void:
	var rows := MenuGroup.list(m, c, "members")
	var host := Net.host()
	var owner := Net.link.owner()
	for id in NetPeople.ranking():
		var r := MenuGroup.row(rows)
		var name := Net.name_of(id)
		var tint := NetColors.of(id)
		NetAvatars.make(r, id, name, 18, tint)
		var dot := ColorRect.new()
		dot.color = tint
		dot.custom_minimum_size = Vector2(3, 16)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(dot)
		var tag := m.tr("NET_YOU") if id == Net.me() else (m.tr("NET_HOST_TAG") if id == owner else "")
		MenuGroup.name_block(r, name + ("  " + tag if not tag.is_empty() else ""), NetPeople.status(Net.info(id)))
		if id == Net.me():
			continue
		var hidden: bool = m.world.holos.hidden.has(id)
		icon(m, r, "eye_off" if hidden else "eye", func() -> String: return m.tr("NET_TIP_SHOW" if hidden else "NET_TIP_HIDE"),
			func() -> void:
				m.world.holos.hide_member(id, not hidden)
				m._go("group"))
		var muted := Net.guard.muted(id)
		icon(m, r, "speaker_off" if muted else "speaker", func() -> String: return m.tr("NET_TIP_UNMUTE" if muted else "NET_TIP_MUTE"),
			Net.mute.bind(id, not muted))
		if host:
			icon(m, r, "prestige", func() -> String: return m.tr("NET_TIP_HOST"), ask.bind(m, "host", id))
			icon(m, r, "kick", func() -> String: return m.tr("NET_TIP_KICK"), ask.bind(m, "kick", id), DANGER)
			icon(m, r, "ban", func() -> String: return m.tr("NET_TIP_BAN"), ask.bind(m, "ban", id), DANGER)


## Bouton d'icône : fond éclairé au survol, infobulle au-dessus (tip, lue au survol).
static func icon(m: PauseMenu, parent: Control, kind: String, tip: Callable, fn: Callable, tint := UiKit.TEXT) -> Button:
	var b := PauseMenu.item(parent, "", fn, MenuGroup.TEXT)
	b.set_meta("no_zoom", true)
	b.custom_minimum_size = Vector2(ICON, ICON)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lit := UiKit.flat(Color(1, 1, 1, 0.12), 0)
	for s in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, lit)
	var i := UiKit.icon(b, kind, ICON - 2, tint)
	i.position = Vector2.ONE
	i.modulate = Color(1, 1, 1, 0.75)
	b.mouse_entered.connect(func() -> void: i.modulate = Color.WHITE)
	b.mouse_exited.connect(func() -> void: i.modulate = Color(1, 1, 1, 0.75))
	MenuTip.attach(m, b, tip)
	return b


## Demande de confirmation : kind (host, kick, ban, close) sur id ; gardée (MenuGroup.confirm) d'une reconstruction à
## l'autre.
static func ask(m: PauseMenu, kind: String, id: int) -> void:
	MenuGroup.confirm = {"kind": kind, "id": id}
	m._go("group")


## Rouvre la modale en attente, si sa cible est encore là.
static func reopen(m: PauseMenu) -> void:
	var kind: String = MenuGroup.confirm.get("kind", "")
	var id: int = MenuGroup.confirm.get("id", 0)
	if not Net.host() or (kind != "close" and id not in Net.members()):
		MenuGroup.confirm = {}
		return
	var no := func() -> void:
		MenuGroup.confirm = {}
		m._go("group")
	var act := {"host": Net.give_host, "kick": Net.kick, "ban": Net.exclude, "close": func(_id: int) -> void: Net.close_group()}
	var yes := func() -> void:
		MenuGroup.confirm = {}
		act[kind].call(id)
		m._go("group")
	var up := kind.to_upper()
	var text := m.tr("NET_%s_TEXT" % up)
	if kind != "close":
		text = text % Net.name_of(id)
	MenuModal.open(m, m.tr("NET_%s_TITLE" % up), text, m.tr("NET_%s_OK" % up), yes, no, kind != "host")
