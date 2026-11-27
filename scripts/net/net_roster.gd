class_name NetRoster
extends RefCounted
## Le groupe tenu par Net (n, l'autoload) : entrée (version, partie fermée), membres et exclus relus du groupe,
## arrivées et départs, places et voisins, ordre des places tenu par l'hôte, nos données de membre publiées,
## exclusion et sourdine.

const MONEY_EVERY := 3000  ## ms entre deux publications de notre argent (données de membre Steam)

static var _money_at := -MONEY_EVERY


static func entered(n: Node, ok: bool, reason: String) -> void:
	n.pending = false
	if not ok:
		n.error = reason
		n.group_changed.emit()
		return
	var link: NetLink = n.link
	if link.owner() == link.me and link.data("v").is_empty():  # on vient de le créer
		link.set_data("v", n.version())
		link.set_data("o", str(link.me))
		link.set_data("t", "1" if n._want_open else "0")  # ouvert : nos amis le trouvent (multijoueur automatique)
	elif link.data("v") != n.version() or link.data("c") == "1":
		n.error = "NET_VERSION" if link.data("v") != n.version() else "NET_CLOSED"
		link.leave()
		reset(n)
		return
	n.error = ""
	n.invites.erase(link.lobby)
	n._published.clear()
	publish(n)
	n._members = present(n)  # ceux déjà là n'« arrivent » pas
	refresh(n)
	n.group_changed.emit()


## Membres, exclus, places et voisins, relus du groupe ; l'hôte y tient l'ordre des places.
static func refresh(n: Node) -> void:
	if not n.in_group():
		return
	var link: NetLink = n.link
	n._excluded = Seating.decode(link.data("x"), n.EXCLUDED_MAX)
	if link.me in n._excluded or link.data("c") == "1":  # exclu, ou partie fermée par l'hôte
		n.error = "NET_EXCLUDED" if link.me in n._excluded else "NET_CLOSED"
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
	n.seats = Seating.ring(Seating.decode(link.data("o")), now)
	var s := Seating.sides(n.seats, link.me)
	n.left = s[0]
	n.right = s[1]
	GameState.online = now.size() >= 2
	link.advertise(n.is_open(), n.version())
	var owner := link.owner()
	if owner != n._owner:  # l'hôte parti, Steam en désigne un autre : le groupe continue sans lui
		var first: bool = n._owner == 0
		n._owner = owner
		if not first and owner > 0:
			n.host_changed.emit(owner)
	n.members_changed.emit()


## Membres du groupe, sans les exclus.
static func present(n: Node) -> Array[int]:
	var out: Array[int] = []
	for id in n.link.members():
		if id not in n._excluded:
			out.append(id)
	return out


## Nos données de membre, au changement seulement : étage, phase, état, n° de prisonnier, dernière épreuve (EventSync),
## argent.
static func publish(n: Node) -> void:
	var now := {"f": GameState.floor_num, "p": GameState.phase, "s": n.state, "n": GameState.prisoner, "e": n.event_mark}
	for k in now:
		var v := str(now[k])
		if n._published.get(k) != v:
			n._published[k] = v
			n.link.set_member_data(k, v)
	var money := str(clampi(int(GameState.money), 0, 999999999999999))  # argent : liste des joueurs, toutes les 3 s au plus
	if n._published.get("m") != money and Time.get_ticks_msec() - _money_at >= MONEY_EVERY:
		_money_at = Time.get_ticks_msec()
		n._published["m"] = money
		n.link.set_member_data("m", money)


static func reset(n: Node) -> void:
	for id in n._members:
		n.guard.forget(id)
	n._members.clear()
	n._excluded.clear()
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


## Sourdine locale pour la session : plus rien de lui (messages, chat).
static func mute(n: Node, id: int, on: bool) -> void:
	n.guard.mute(id, on)
	if on and n.link:
		n.link.close(id)
	n.members_changed.emit()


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
