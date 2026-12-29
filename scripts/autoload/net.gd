extends Node
## Autoload : le multijoueur. Un groupe (lobby) de Seating.MAX joueurs au plus, chacun dans sa salle et sa propre
## partie : le réseau ne fait que montrer les autres, rien de ce qu'il apporte ne touche la partie locale (argent,
## sauvegarde, objets), sauf le départ d'une épreuve commune (TrialSync), qui suit ses propres règles. Transport : Steam (SteamLink, relais seulement) ou, dans l'éditeur, des instances locales
## (LocalLink, argument --net=local). Tout ce qui arrive passe ici : expéditeur membre, ni exclu ni en sourdine,
## débit (NetGuard), type attendu et forme exacte (Wire), texte rendu inerte (SafeText). Rien en headless.

signal group_changed  ## groupe rejoint ou quitté
signal members_changed  ## arrivée, départ, places
signal member_info_changed(id: int)  ## étage, phase, état, n° de prisonnier
signal chat(id: int, text: String)  ## message de chat, nettoyé et filtré (le nôtre compris)
signal arrived(id: int)
signal departed(id: int)
signal invited(inviter: int)  ## invitation reçue : on ne la rejoint qu'à la demande du joueur
signal received(id: int, kind: int, bytes: PackedByteArray)  ## message vérifié, d'un expéditeur qui doit l'envoyer
signal watch_asked(id: int, on: bool)  ## un membre veut (ou ne veut plus) voir notre caméra
signal watching_changed  ## le joueur que montre notre grand écran a changé
signal host_changed(id: int)  ## nouvel hôte : l'ancien est parti (Steam en désigne un) ou lui a cédé la place
signal avatar_loaded(id: int)  ## avatar Steam de id arrivé (NetAvatars)

const PROTOCOL := "27"  ## à changer avec Wire : deux versions différentes ne se rejoignent pas
const PER_FRAME := 64  ## messages lus au plus par image
const PUBLISH := 0.5  ## s entre deux relevés de nos données de membre
const CHAT_MAX := 120  ## caractères d'un message de chat
const EXCLUDED_MAX := 20
const INVITES_MAX := 5

var link: NetLink  ## null : hors ligne
var guard := NetGuard.new()
var seats: Array[int] = []  ## anneau des places
var left := 0  ## voisin de gauche (côté −x), 0 : personne
var right := 0
var watching := 0  ## joueur dont notre grand écran montre la caméra, 0 : aucun
var state := 0  ## notre état publié (Wire.View)
var trial_mark := ""  ## notre dernière épreuve publiée (TrialSync), vide : on ne peut pas en avoir
var invites := {}  ## groupe -> qui nous y invite
var error := ""  ## dernier échec : clé de traduction
var pending := false  ## création ou entrée dans un groupe en cours
var _owner := 0  ## hôte connu au dernier relevé
var _want_open := false  ## le groupe qu'on crée est ouvert aux amis (multijoueur automatique)
var detail := ""  ## raison précise d'un démarrage raté, en clair (console `net`)
var rtt := {}  ## id -> dernier aller-retour d'un ping (ms)
var auto := NetAuto.new()  ## multijoueur automatique au lancement
var _members: Array[int] = []
var _excluded: Array[int] = []  ## bannis (donnée du groupe `x`), jusqu'au prochain changement d'hôte
var _kicked: Array[int] = []  ## exclus (`y`) : l'hôte les retire dès qu'ils sont partis, ils peuvent revenir
var _queued: Array[int] = []  ## amis invités seul : invités dès la partie créée
var _pings := {}  ## jeton -> [destinataire, instant d'envoi]
var _published := {}
var _publish_t := 0.0
var _flatpak: LinuxSteam  ## relance en cours dans le bac à sable de Steam Flatpak (Linux)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # invitations et groupe vivent aussi menu ouvert, partie en pause
	if DisplayServer.get_name() == "headless":
		return
	LinuxSteam.confirm()
	_flatpak = LinuxSteam.relaunch()
	if _flatpak == null:
		_start()
	else:
		LinuxSteam.quiet(true)


func _start() -> void:
	var local := OS.has_feature("editor") and "--net=local" in OS.get_cmdline_user_args()
	link = LocalLink.new() if local else SteamLink.new()
	error = link.start()
	if not error.is_empty():
		detail = link.detail
		link = null
		return
	link.entered.connect(_on_entered)
	link.lost.connect(_on_lost)
	link.members_changed.connect(_refresh)
	link.data_changed.connect(_on_data)
	link.chat.connect(_on_chat)
	link.session_asked.connect(_on_session)
	link.invited.connect(_on_invited)
	link.join_asked.connect(join_group)
	link.name_changed.connect(func(id: int) -> void: member_info_changed.emit(id))
	link.avatar_loaded.connect(func(id: int) -> void: avatar_loaded.emit(id))
	auto.n = self
	link.presence_changed.connect(auto.poke)
	Settings.changed.connect(auto.setting_changed)
	var lobby := _launch_lobby()
	if lobby:
		join_group(lobby)
	else:
		auto.start()


func _process(delta: float) -> void:
	if _flatpak:
		if _flatpak.tick(delta):
			return
		LinuxSteam.quiet(false)
		_start()
		detail = _flatpak.note + ("" if detail.is_empty() else " ; " + detail)
		_flatpak = null
	if link == null:
		return
	link.poll()
	auto.tick(delta)
	_publish_t -= delta
	var due := _publish_t <= 0.0
	if due:
		_publish_t = PUBLISH
		NetRoster.presence(self)  # nos amis voient notre étage, en groupe ou non
	if not in_group():
		return
	for m in link.receive(PER_FRAME):
		_receive(m[0], m[1])
	if due:
		_publish()


func _exit_tree() -> void:
	if link:
		_hand_over()
		link.shutdown()  # avant la destruction de l'extension (plantage à la fermeture sinon)
		link = null


func online() -> bool:
	return link != null


func in_group() -> bool:
	return link != null and link.lobby != 0


func me() -> int:
	return link.me if link else 0


## Horloge commune du groupe (s, temps Unix : NetLink.clock).
func clock() -> int:
	return link.clock() if link else int(Time.get_unix_time_from_system())


func host() -> bool:
	return in_group() and link.owner() == link.me


func members() -> Array[int]:
	return _members.duplicate()


## Groupe ouvert aux amis des membres (sinon sur invitation seulement).
## Nous ouvrons le groupe à nos amis (réglage friends_open, à chacun le sien) : notre présence Steam l'annonce.
func is_open() -> bool:
	return in_group() and bool(Settings.get_value("friends_open"))


## Notre pseudo Steam, vide hors ligne.
func my_name() -> String:
	return link.name_of(link.me) if link else ""


## Pseudo d'un membre (« ? » tant que Steam ne l'a pas donné).
func name_of(id: int) -> String:
	var n := link.name_of(id) if link else ""
	return n if not n.is_empty() else "?"


## Étage, phase, état, n° de prisonnier et argent d'un membre (NetPeople).
func info(id: int) -> Dictionary:
	return NetPeople.info(id)


## À plusieurs dans un groupe : l'interface multijoueur (liste, chat) ne s'affiche qu'alors.
func social() -> bool:
	return in_group() and _members.size() >= 2


## Actions du joueur (menu, Steam) : le mode automatique s'arrête pour la session.
func create_group(open := false) -> void:
	auto.stop()
	_create(open)


## Depuis une autre partie (liste du menu, Steam), on quitte d'abord la sienne : une partie à la fois.
func join_group(lobby: int) -> void:
	auto.stop()
	if link and lobby > 0 and lobby != link.lobby and not pending:
		_leave()
	_join(lobby)


func leave_group() -> void:
	auto.stop()
	_leave()


func _create(open: bool) -> void:
	if link and not in_group() and not pending:
		_want_open = open
		error = ""
		pending = true
		group_changed.emit()
		link.create(open)


## Grand écran : regarder la caméra de id, ou plus personne (0).
func watch(id: int) -> void:
	if id == watching or (id != 0 and (id == me() or id not in _members)):
		return
	if watching:
		send(watching, Wire.bare(Wire.UNWATCH), true)
	watching = id
	if id:
		send(id, Wire.bare(Wire.WATCH), true)
	watching_changed.emit()


## Voisin présent : à gauche ou à droite, au même numéro d'étage que nous (quelle que soit sa phase).
func present(id: int) -> bool:
	return id != 0 and (id == left or id == right) and info(id).get("f", 1) == GameState.floor_num


## Une partie à la fois : pour en rejoindre une autre, il faut d'abord quitter (ou fermer) la sienne.
func _join(lobby: int) -> void:
	if link == null or lobby <= 0 or lobby == link.lobby or pending:
		return
	if in_group():
		error = "NET_LEAVE_FIRST"
		group_changed.emit()
		return
	error = ""
	pending = true
	group_changed.emit()
	link.join(lobby)


func _leave() -> void:
	if not in_group():
		return
	_hand_over()
	link.leave()
	_reset()


## Hôte qui part : sa place revient au plus ancien des autres (NetRoster.eldest), pas à celui que Steam tirerait.
func _hand_over() -> void:
	if host():
		var heir := NetRoster.eldest(self, link.me)
		if heir:
			link.set_owner(heir)


## Hôte : groupe ouvert aux amis des membres, ou sur invitation seulement.
## Chaque membre ouvre ou non le groupe aux siens (donnée de membre `t`, présence Steam) ; le lobby s'ouvre dès qu'un
## membre l'ouvre (NetRoster.sync_open). Hors groupe : vaut pour la prochaine partie.
func set_open(open: bool) -> void:
	Settings.set_value("friends_open", open)
	if in_group():
		NetRoster.publish(self)
		link.advertise(is_open(), version())
		NetRoster.sync_open(self)


## Seul, la partie est d'abord créée (ouverte à nos amis selon `friends_open`), l'invitation part ensuite.
func invite(id: int) -> bool:
	if in_group():
		return link.invite(id)
	if link == null or id <= 0:
		return false
	if id not in _queued:
		_queued.append(id)
	create_group(Settings.get_value("friends_open"))
	return true


## Petit avatar Steam de id (vérifié), null s'il n'est pas encore arrivé.
func avatar(id: int) -> Image:
	return link.avatar(id) if link and id > 0 else null


func invite_dialog() -> void:
	if in_group():
		link.invite_dialog()


## Parties ouvertes de nos amis (même version du jeu), hors la nôtre : [[ami, groupe, joueurs, favori], …] (NetGames).
func open_games() -> Array:
	return NetGames.list(self)


func friends() -> Array:
	return link.friends() if link else []


## Hôte : cède sa place à id (Steam la lui donne ; l'hôte qui quitte la partie la cède au plus ancien).
func give_host(id: int) -> void:
	if host() and id in _members and id != link.me:
		link.set_owner(id)


## Hôte : bannit id jusqu'au prochain changement d'hôte (NetRoster).
func exclude(id: int) -> void:
	NetRoster.exclude(self, id)


## Hôte : exclut id, qui pourra revenir (NetRoster).
func kick(id: int) -> void:
	NetRoster.kick(self, id)


func mute(id: int, on: bool) -> void:
	NetRoster.mute(self, id, on)


func say(text: String) -> bool:
	if not in_group() or not guard.allow_chat(link.me):
		return false
	var clean := SafeText.clean(text, CHAT_MAX)
	return not clean.is_empty() and link.say(clean)


## Message direct vers un membre (seulement un membre, jamais soi).
func send(to: int, bytes: PackedByteArray, reliable: bool) -> void:
	if in_group() and to in _members and to != link.me and link.send(to, bytes, reliable):
		guard.sent(to, bytes.size(), Wire.kind(bytes))


## Console `net ping` (NetInbox).
func ping_all() -> void:
	NetInbox.ping_all(self)


## Version du protocole et du jeu, et édition (démo, bêta fermée) : un groupe n'accueille que la même. Les vitres et le
## grand écran montrent la salle des autres : celle d'un joueur bien plus avancé dévoilerait la suite.
func version() -> String:
	var v := PROTOCOL + "/" + str(ProjectSettings.get_setting("application/config/version", "0"))
	return v + "/" + Edition.mode() if Edition.limited() else v


## +connect_lobby <id> : Steam lance le jeu pour rejoindre un groupe (invitation acceptée, jeu fermé).
func _launch_lobby() -> int:
	var args := OS.get_cmdline_args()
	var i := args.find("+connect_lobby")
	return Seating.id_of(args[i + 1]) if i >= 0 and i + 1 < args.size() else 0


func _receive(id: int, bytes: PackedByteArray) -> void:
	NetInbox.message(self, id, bytes)


func _on_entered(ok: bool, reason: String) -> void:
	NetRoster.entered(self, ok, reason)
	auto.entered(in_group())  # entré puis renvoyé (version, partie fermée) : un échec aussi


func _on_lost() -> void:
	pending = false
	error = "NET_LOST"
	_reset()


func _on_data(id: int) -> void:
	if id == 0:
		_refresh()
	elif id in _members:
		NetColors.assign(self)  # ses favorites ont pu changer
		NetRoster.sync_open(self)  # ou son ouverture aux amis
		member_info_changed.emit(id)


func _on_chat(id: int, text: String) -> void:
	NetInbox.chat(self, id, text)


func _on_session(id: int) -> void:
	NetInbox.session(self, id)


func _on_invited(inviter: int, lobby: int) -> void:
	invites.erase(lobby)  # la plus récente en dernier
	invites[lobby] = inviter
	while invites.size() > INVITES_MAX:
		invites.erase(invites.keys()[0])
	invited.emit(inviter)


func _refresh() -> void:
	NetRoster.refresh(self)


func _publish() -> void:
	NetRoster.publish(self)
	GroupWatch.tick(PUBLISH)


func _reset() -> void:
	NetRoster.reset(self)
