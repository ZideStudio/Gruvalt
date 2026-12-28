class_name NetRoster
extends RefCounted
## Le groupe tenu par Net (n, l'autoload) : entrée (version), membres et exclus relus du groupe, arrivées et départs,
## places et voisins, ordre des places, ordre d'arrivée et couleurs (NetColors) tenus par l'hôte, nos données de
## membre et notre présence Steam publiées, exclusion (`y` : on peut revenir), bannissement (`x` : jusqu'au prochain
## changement d'hôte, qui vide les deux listes) et sourdine.

const MONEY_EVERY := 3000  ## ms entre deux publications de notre argent (données de membre Steam)

static var _money_at := -MONEY_EVERY


static func entered(n: Node, ok: bool, reason: String) -> void:
	n.pending = false
	if not ok:
		n.error = reason
		n._queued.clear()
		n.group_changed.emit()
		return
	var link: NetLink = n.link
	if link.owner() == link.me and link.data("v").is_empty():  # on vient de le créer
		link.set_data("v", n.version())
		link.set_data("o", str(link.me))
		link.set_data("t", "1" if n._want_open else "0")  # ouvert : nos amis le trouvent (multijoueur automatique)
	elif link.data("v") != n.version():
		n.error = "NET_VERSION"
		link.leave()
		reset(n)
		return
	n.error = ""
	n.invites.erase(link.lobby)
	n._published.clear()
	publish(n)
	n._members = present(n)  # ceux déjà là n'« arrivent » pas
	refresh(n)
	for id in n._queued:  # amis invités avant d'avoir une partie
		link.invite(id)
	n._queued.clear()
	n.group_changed.emit()


## Membres, exclus, places et voisins, relus du groupe ; l'hôte y tient l'ordre des places.
static func refresh(n: Node) -> void:
	if not n.in_group():
		return
	var link: NetLink = n.link
	n._excluded = Seating.decode(link.data("x"), n.EXCLUDED_MAX)
	n._kicked = Seating.decode(link.data("y"), n.EXCLUDED_MAX)
	if link.me in n._excluded or link.me in n._kicked:
		n.error = "NET_EXCLUDED" if link.me in n._excluded else "NET_KICKED"
		n.leave_group()
		return
	var now := present(n)
	for id in now:
		if id not in n._members and id != link.me:
			n.arrived.emit(id)
	for id in n._members:
		if id not in now:
			n.guard.forget(id)
			link.close(id)
			n.rtt.erase(id)
			n.departed.emit(id)
			if id == n.watching:
				n.watching = 0
				n.watching_changed.emit()
	n._members = now
	if n.host():
		_seat_newcomers(n)
		_keep_arrivals(n)
		_forget_kicked(n)
		NetColors.assign(n)
		sync_open(n)
	n.seats = Seating.ring(Seating.decode(link.data("o")), now)
	var s := Seating.sides(n.seats, link.me)
	n.left = s[0]
	n.right = s[1]
	GameState.online = now.size() >= 2
	link.advertise(n.is_open(), n.version())
	var owner := link.owner()
	if owner != n._owner:  # l'hôte parti, la place passe à un autre : le groupe continue sans lui
		var first: bool = n._owner == 0
		var gone: bool = n._owner not in now
		n._owner = owner
		var heir := eldest(n, 0)
		if not first and owner > 0:
			if owner == link.me:  # nouvel hôte : bannis et exclus de l'ancien sont libres
				link.set_data("x", "")
				link.set_data("y", "")
			if owner == link.me and gone and heir > 0 and heir != owner:  # Steam a choisi : le plus ancien la reprend
				link.set_owner(heir)
			else:
				n.host_changed.emit(owner)
	n.members_changed.emit()


## Le membre présent arrivé le premier (donnée `j`, puis ordre de Steam), but excepté ; 0 : personne.
static func eldest(n: Node, but: int) -> int:
	for list in [Seating.decode(n.link.data("j")), n._members]:
		for id in list:
			if id != but and id in n._members:
				return id
	return 0


## Membres du groupe, sans les bannis ni les exclus.
static func present(n: Node) -> Array[int]:
	var out: Array[int] = []
	for id in n.link.members():
		if id not in n._excluded and id not in n._kicked:
			out.append(id)
	return out


## Nos données de membre, au changement seulement : étage, phase, état, n° de prisonnier, dernière épreuve (TrialSync),
## plus haut étage, prestige et supplémentaire (ControlPeople), argent et blocs cassés de la partie (GroupWatch).
static func publish(n: Node) -> void:
	var now := {"f": GameState.floor_num, "p": GameState.phase, "s": n.state, "n": GameState.prisoner, "e": n.trial_mark,
		"h": HoloPalette.encode_favorites(NetColors.mine()), "t": "1" if n.is_open() else "0",
		"u": GameState.max_floor, "g": GameState.prestige, "x": mini(GameState.prestige_extra, 99999)}
	for k in now:
		var v := str(now[k])
		if n._published.get(k) != v:
			n._published[k] = v
			n.link.set_member_data(k, v)
	if Time.get_ticks_msec() - _money_at < MONEY_EVERY:  # argent (liste des joueurs) et blocs : toutes les 3 s au plus
		return
	var slow := {"m": str(clampi(int(GameState.money), 0, 999999999999999)),
		"k": str(clampi(int(GameState.journal.overall().b), 0, 999999999999))}
	for k in slow:
		if n._published.get(k) != slow[k]:
			_money_at = Time.get_ticks_msec()
			n._published[k] = slow[k]
			n.link.set_member_data(k, slow[k])


## Présence Steam, au changement : `gv` (« étage:phase ») : nos amis voient où on en est (NetPeople.friend) ; `ga`
## (« 1 » : seuls dans une partie hébergée par le multijoueur automatique, « 0 » sinon) : NetAuto d'un ami seul aussi
## ne rejoint que la plus ancienne des deux, l'autre vient à nous ; `gn` (joueurs de notre partie) et `gh` (« 1 » :
## on l'héberge) : ses amis la voient dans leurs listes (NetGames).
static func presence(n: Node) -> void:
	var now := {"gv": "%d:%d" % [GameState.floor_num, GameState.phase],
		"ga": "1" if n.auto.hosted and n.in_group() and n.members().size() <= 1 else "0",
		"gn": str(n.members().size()), "gh": "1" if n.host() else "0"}
	for k in now:
		if n._published.get(k) != now[k]:
			n._published[k] = now[k]
			n.link.set_presence(k, now[k])


## Hôte : le lobby est ouvert aux amis (Steam) dès qu'un membre présent l'ouvre aux siens (donnée de membre `t`).
static func sync_open(n: Node) -> void:
	if not n.host():
		return
	var open: bool = n.is_open()
	for id in n._members:
		open = open or n.link.member_data(id, "t") == "1"
	if n.link.data("t") != ("1" if open else "0"):
		n.link.set_open(open)
		n.link.set_data("t", "1" if open else "0")


static func reset(n: Node) -> void:
	for id in n._members:
		n.guard.forget(id)
	n._members.clear()
	n._excluded.clear()
	n._kicked.clear()
	n.seats.clear()
	n.left = 0
	n.right = 0
	n.rtt.clear()
	if n.watching:
		n.watching = 0
		n.watching_changed.emit()
	n._owner = 0
	GameState.online = false
	n.group_changed.emit()
	n.members_changed.emit()


## Hôte : exclut id du groupe ; tous les clients honnêtes coupent alors sa session et ignorent ses messages.
static func exclude(n: Node, id: int) -> void:
	if n.host() and id != n.link.me and id not in n._excluded:
		n._excluded.append(id)
		if n._excluded.size() > n.EXCLUDED_MAX:
			n._excluded.remove_at(0)
		n.link.set_data("x", Seating.encode(n._excluded))


## Hôte : exclut id ; tous les clients honnêtes coupent sa session, lui part ; il pourra revenir (_forget_kicked).
static func kick(n: Node, id: int) -> void:
	if n.host() and id != n.link.me and id not in n._kicked:
		n._kicked.append(id)
		if n._kicked.size() > n.EXCLUDED_MAX:
			n._kicked.remove_at(0)
		n.link.set_data("y", Seating.encode(n._kicked))


## Hôte : un exclu parti du groupe sort de la liste, il peut revenir.
static func _forget_kicked(n: Node) -> void:
	var kept: Array[int] = []
	var inside: Array[int] = n.link.members()
	for id in n._kicked:
		if id in inside:
			kept.append(id)
	if kept.size() != n._kicked.size():
		n._kicked = kept
		n.link.set_data("y", Seating.encode(kept))


## Sourdine locale pour la session : plus rien de lui (messages, chat).
static func mute(n: Node, id: int, on: bool) -> void:
	n.guard.mute(id, on)
	if on and n.link:
		n.link.close(id)
	n.members_changed.emit()


## L'hôte tient l'ordre d'arrivée (donnée `j`) : les partis en sortent, les arrivants s'ajoutent au bout.
static func _keep_arrivals(n: Node) -> void:
	var order: Array[int] = []
	for id in Seating.decode(n.link.data("j")):
		if id in n._members:
			order.append(id)
	for id in n._members:
		if id not in order:
			order.append(id)
	var text := Seating.encode(order)
	if text != n.link.data("j"):
		n.link.set_data("j", text)


## L'hôte place chaque arrivant à une place tirée au hasard et retire les partis.
static func _seat_newcomers(n: Node) -> void:
	var link: NetLink = n.link
	var order: Array[int] = []
	for id in Seating.decode(link.data("o")):
		if id in n._members:
			order.append(id)
	for id in n._members:
		order = Seating.seat(order, id)
	var text := Seating.encode(order)
	if text != link.data("o"):
		link.set_data("o", text)
