class_name NetInbox
extends RefCounted
## Ce qui arrive d'un membre, pour Net (n, l'autoload) : messages directs (expéditeur membre, ni exclu ni en sourdine,
## débit, forme exacte, et type attendu de cet expéditeur-là), chat, demandes de session. Tout écart est compté
## (NetGuard) : trop d'écarts, sourdine pour la session.

## Ce qu'envoie un voisin présent (même étage) ou le joueur que l'on regarde.
const NEIGHBOR := [Wire.STATUS, Wire.GRID, Wire.GRID_CELL]
## Ce que seul le joueur regardé envoie.
const WATCHED := [Wire.FRAGS, Wire.VIEW, Wire.LIFT]
## Ce que tout membre peut envoyer : sa pose et ses skins (son hologramme chez chacun, Holograms ; sa silhouette chez
## ses voisins), sa dernière épreuve (son destinataire juge s'il la suit : TrialSync), son résultat d'épreuve commune
## (gardé seulement par ceux de la même : TrialRanking), son avancée (avis du Chat : WireClimb).
const ANYONE := [Wire.POSE, Wire.LOOK, Wire.TRIAL, Wire.RANK, Wire.CLIMB]


static func message(n: Node, id: int, bytes: PackedByteArray) -> void:
	if id not in n._members or id == n.link.me or id in n._excluded:
		return  # pas un membre (ou illisible) : rien à compter chez lui
	if not n.guard.allow(id, bytes.size()):
		return
	var kind := Wire.kind(bytes)
	if not Wire.valid(bytes):
		n.guard.drop(id)
		return
	n.guard.count(kind, bytes.size(), false)
	if kind == Wire.PING:
		n.send(id, Wire.token(Wire.PONG, Wire.read_token(bytes)), true)
	elif kind == Wire.PONG and n._pings.has(Wire.read_token(bytes)) and n._pings[Wire.read_token(bytes)][0] == id:
		var t := Wire.read_token(bytes)
		n.rtt[id] = Time.get_ticks_msec() - n._pings[t][1]
		n._pings.erase(t)
	elif kind == Wire.WATCH or kind == Wire.UNWATCH:
		n.watch_asked.emit(id, kind == Wire.WATCH)
	elif (kind == Wire.MARKET and id == n.link.owner()) or (kind == Wire.SALES and n.host()):
		n.received.emit(id, kind, bytes)  # le cours vient de l'hôte seul, les ventes ne vont qu'à lui
	elif (kind in NEIGHBOR and (n.present(id) or id == n.watching)) or (kind in WATCHED and id == n.watching) \
			or kind in ANYONE:
		n.received.emit(id, kind, bytes)
	else:
		n.guard.drop(id)  # d'un type que cet expéditeur n'a pas à envoyer


## Console `net ping` : un aller-retour vers chaque membre (les réponses arrivent dans rtt).
static func ping_all(n: Node) -> void:
	n._pings.clear()
	for id in n._members:
		if id != n.link.me:
			var t := randi()
			n._pings[t] = [id, Time.get_ticks_msec()]
			n.send(id, Wire.token(Wire.PING, t), true)


static func chat(n: Node, id: int, text: String) -> void:
	if id not in n._members or id in n._excluded or n.guard.muted(id):
		return
	if id != n.link.me and not n.guard.allow_chat(id):
		return
	var clean := SafeText.clean(text.substr(0, 512), n.CHAT_MAX)
	if id != n.link.me:
		clean = SafeText.clean(n.link.filter(id, clean), n.CHAT_MAX)
	if not clean.is_empty():
		n.chat.emit(id, clean)


static func session(n: Node, id: int) -> void:
	n._refresh()  # il vient peut-être d'arriver
	if id in n._members and id not in n._excluded and not n.guard.muted(id):
		n.link.accept(id)
