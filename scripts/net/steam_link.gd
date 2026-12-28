class_name SteamLink
extends NetLink
## Transport Steam : groupes (lobbies : données, chat) et Steam Networking Messages, par les relais de Valve seulement
## (ICE désactivé : aucune IP échangée, aucun port ouvert ; chiffré, expéditeur authentifié par Steam). L'extension
## GodotSteam est appelée par Engine.get_singleton, sans son nom de classe : là où elle manque (Windows ARM64), le
## script compile quand même et le jeu reste en solo. Constantes de Steamworks relevées dans GodotSteam 4.24.

const LOBBY_PRIVATE := 0  ## sur invitation seulement
const LOBBY_FRIENDS := 1  ## les amis des membres rejoignent depuis leur liste d'amis
const SEND_UNRELIABLE := 1  ## non fiable, sans Nagle : part tout de suite
const SEND_RELIABLE := 8
const SEND_RESTART := 32  ## session rompue : relancée d'elle-même
const ICE_ENABLE := 104  ## k_ESteamNetworkingConfig_P2P_Transport_ICE_Enable
const ICE_DISABLE := 0  ## relais seulement
const INIT_OK := 0
const RESULT_OK := 1
const ENTER_OK := 1  ## k_EChatRoomEnterResponseSuccess
const CONNECTED := 3  ## k_ESteamNetworkingConnectionState_Connected
const FILTER_CHAT := 2
const FILTER_NAME := 3
const FRIENDS_IMMEDIATE := 4
const OFFLINE := 0
const CHAT_MESSAGE := 1
const NAME_MAX := 24
const AVATAR_MAX := 184  ## côté du plus grand avatar Steam : au-delà, refusé
const PRESENCE_MAX := 32  ## présence d'un ami lue (caractères) : au-delà, ignorée

var _steam: Object
var _app_id := 0
var _names := {}  ## id -> pseudo nettoyé et filtré (oublié quand Steam signale un changement)
var _asked := -100000  ## dernière demande des présences de nos amis (ms)
var _links := []  ## [signal, Callable] branchés sur l'extension : débranchés à la fermeture
var _advertised := 0  ## groupe annoncé dans notre présence Steam (« Rejoindre la partie »), 0 : aucun
var _peeked := {}  ## autre groupe -> dernière demande de ses données (ms)


func start() -> String:
	if not Engine.has_singleton("Steam"):
		detail = "extension GodotSteam non chargée (bibliothèques absentes à côté du jeu ?)"
		return "NET_NO_STEAM"
	var steam := Engine.get_singleton("Steam")
	var home := OS.get_environment("HOME")
	var snap := LinuxSteam.snap_home(steam)
	if not snap.is_empty():
		OS.set_environment("HOME", snap)  # Steam Snap : son ~/.steam, le temps de l'initialisation
	var error := _open(steam)
	if not snap.is_empty():
		OS.set_environment("HOME", home)
		detail = "Steam Snap (%s) : %s" % [snap, "ok" if error.is_empty() else detail]
	if not error.is_empty():
		return error
	_steam = steam
	_steam.setGlobalConfigValueInt32(ICE_ENABLE, ICE_DISABLE)  # avant toute connexion
	_steam.initRelayNetworkAccess()
	_steam.initFilterText()
	me = _steam.getSteamID()
	for link in [["lobby_created", _on_created], ["lobby_joined", _on_joined], ["lobby_chat_update", _on_member],
			["lobby_data_update", _on_data], ["lobby_message", _on_chat], ["lobby_invite", _on_invite],
			["lobby_kicked", _on_kicked], ["join_requested", _on_join_requested], ["join_game_requested", _on_join_game],
			["network_messages_session_request", _on_session], ["persona_state_change", _on_persona],
			["friend_rich_presence_update", _on_presence], ["avatar_image_loaded", _on_avatar]]:
		if not _steam.has_signal(link[0]):
			continue
		_steam.connect(link[0], link[1])
		_links.append(link)
	return ""


## Steam présent et initialisé ; sinon la clé d'erreur, et la raison dans detail.
func _open(steam: Object) -> String:
	if not bool(steam.isSteamRunning()):
		detail = "Steam ne tourne pas (isSteamRunning)"
		return "NET_NO_STEAM"  # pas d'essai : l'API écrirait son échec dans la sortie
	# Réglage de GodotSteam ; sous Windows, l'API Steam ne voit pas l'App ID qu'il pose dans l'environnement après
	# coup : hors de Steam, steam_appid.txt à côté de l'exe (builds de test) le lui donne.
	_app_id = int(ProjectSettings.get_setting("steam/initialization/app_data/app_id", 480))
	var res = steam.steamInitEx(_app_id, false)
	if not res is Dictionary or int(res.get("status", -1)) != INIT_OK:
		var d: Dictionary = res if res is Dictionary else {}
		detail = "init refusée par Steam (statut %s) : %s" % [d.get("status", "?"), d.get("verbal", "?")]
		return "NET_NO_STEAM"
	return ""


## Fermeture du jeu, moteur encore vivant : on quitte le groupe, on débranche tout ce que l'extension appelle chez nous
## et on arrête Steam. Sinon GodotSteam, détruit après le moteur, émet encore (groupe quitté, présence effacée) vers des
## objets déjà libérés : plantage à la fermeture.
func shutdown() -> void:
	if _steam == null:
		return
	leave()
	for link in _links:
		if _steam.is_connected(link[0], link[1]):
			_steam.disconnect(link[0], link[1])
	_links.clear()
	_steam.steamShutdown()
	_steam = null


func logged_on() -> bool:
	return bool(_steam.loggedOn())


func poll() -> void:
	_steam.run_callbacks()


func receive(max_count: int) -> Array:
	var out := []
	for m in _steam.receiveMessagesOnChannel(0, max_count):
		var from := _sender(m.get("identity") if m is Dictionary else null)
		var bytes = m.get("payload") if m is Dictionary else null
		if from > 0 and bytes is PackedByteArray:
			out.append([from, bytes])
		else:
			out.append([0, PackedByteArray()])  # expéditeur illisible : refusé par Net
	return out


## Expéditeur d'un message reçu : « identity » dans GodotSteam 4.24 (authentifiée par Steam), en nombre ou en texte
## (« steamid:7656… »), selon les versions ; 0 si illisible.
static func _sender(identity: Variant) -> int:
	if identity is int:
		return maxi(identity, 0)
	if identity is String:
		return Seating.id_of(identity.trim_prefix("steamid:"))
	return 0


func send(to: int, bytes: PackedByteArray, reliable: bool) -> bool:
	var flags := (SEND_RELIABLE if reliable else SEND_UNRELIABLE) | SEND_RESTART
	return to != me and int(_steam.sendMessageToUser(to, bytes, flags, 0)) == RESULT_OK


func accept(id: int) -> void:
	_steam.acceptSessionWithUser(id)


func close(id: int) -> void:
	_steam.closeSessionWithUser(id)


func create(open: bool) -> void:
	_steam.createLobby(LOBBY_FRIENDS if open else LOBBY_PRIVATE, Seating.MAX)


func join(id: int) -> void:
	_steam.joinLobby(id)


func leave() -> void:
	advertise(false)
	if lobby:
		_steam.leaveLobby(lobby)
	lobby = 0


func advertise(on: bool, mark := "") -> void:
	var want := lobby if on else 0
	if want != _advertised:
		_advertised = want
		_steam.setRichPresence("connect", "+connect_lobby %d" % want if want else "")
		_steam.setRichPresence("gruvalt", mark if want else "")


func open_games(mark: String) -> Array:
	var out := []
	var ask := Time.get_ticks_msec() - _asked > 10000  # présences redemandées toutes les 10 s au plus
	if ask:
		_asked = Time.get_ticks_msec()
	for f in friends():
		if not f[2]:
			continue
		if ask:
			_steam.requestFriendRichPresence(f[0])
		var parts := str(_steam.getFriendRichPresence(f[0], "connect")).strip_edges().split(" ", false)
		var game := Seating.id_of(parts[1]) if parts.size() == 2 and parts[0] == "+connect_lobby" else 0
		if game > 0 and game != lobby and str(_steam.getFriendRichPresence(f[0], "gruvalt")) == mark:
			out.append([f[0], game])
	return out


## Ordre d'arrivée (`j`) d'un groupe d'ami où l'on n'est pas : ses données redemandées toutes les 10 s au plus.
func members_of(game: int) -> Array[int]:
	if game <= 0 or game == lobby:
		return []
	if Time.get_ticks_msec() - int(_peeked.get(game, -100000)) > 10000:
		if _peeked.size() > 64:
			_peeked.clear()
		_peeked[game] = Time.get_ticks_msec()
		_steam.requestLobbyData(game)
	return Seating.decode(str(_steam.getLobbyData(game, "j")))


func set_open(open: bool) -> void:
	if lobby:
		_steam.setLobbyType(lobby, LOBBY_FRIENDS if open else LOBBY_PRIVATE)


func set_owner(id: int) -> bool:
	return lobby != 0 and bool(_steam.setLobbyOwner(lobby, id))


func invite(id: int) -> bool:
	return lobby != 0 and bool(_steam.inviteUserToLobby(lobby, id))


func invite_dialog() -> void:
	if lobby:
		_steam.activateGameOverlayInviteDialog(lobby)


func members() -> Array[int]:
	var out: Array[int] = []
	if lobby:
		for i in mini(int(_steam.getNumLobbyMembers(lobby)), Seating.MAX):
			var id := int(_steam.getLobbyMemberByIndex(lobby, i))
			if id > 0 and id not in out:
				out.append(id)
	return out


func owner() -> int:
	return int(_steam.getLobbyOwner(lobby)) if lobby else 0


func data(key: String) -> String:
	return str(_steam.getLobbyData(lobby, key)) if lobby else ""


func set_data(key: String, value: String) -> void:
	if lobby:
		_steam.setLobbyData(lobby, key, value)


func member_data(id: int, key: String) -> String:
	return str(_steam.getLobbyMemberData(lobby, id, key)) if lobby else ""


func set_member_data(key: String, value: String) -> void:
	if lobby:
		_steam.setLobbyMemberData(lobby, key, value)


func say(text: String) -> bool:
	return lobby != 0 and bool(_steam.sendLobbyChatMsg(lobby, text))


func name_of(id: int) -> String:
	if _names.has(id):
		return _names[id]
	var raw := str(_steam.getPersonaName() if id == me else _steam.getFriendPersonaName(id))
	var clean := SafeText.clean(raw, NAME_MAX)
	if id != me:
		clean = SafeText.clean(str(_steam.filterText(FILTER_NAME, id, clean)), NAME_MAX)
	if not clean.is_empty() and clean != "[unknown]":
		_names[id] = clean  # inconnu : redemandé la prochaine fois
		return clean
	return ""


func friends() -> Array:
	var on := []
	var off := []
	for i in mini(int(_steam.getFriendCount(FRIENDS_IMMEDIATE)), 500):
		var id := int(_steam.getFriendByIndex(i, FRIENDS_IMMEDIATE))
		if id > 0:
			var online := int(_steam.getFriendPersonaState(id)) != OFFLINE  # invisible : vu hors ligne
			(on if online else off).append([id, name_of(id), online])
	return on + off


func avatar(id: int) -> Image:
	var handle := int(_steam.getSmallFriendAvatar(id))
	if handle == 0 and id != me:  # inconnu de notre client (pas un ami) : demandé, persona_state_change suivra
		_steam.requestUserInformation(id, false)
	if handle <= 0:  # -1 : en chargement (avatar_image_loaded)
		return null
	var dim = _steam.getImageSize(handle)
	var raw = _steam.getImageRGBA(handle)
	if not dim is Dictionary or not raw is Dictionary or not bool(raw.get("success", false)):
		return null
	var w := int(dim.get("width", 0))
	var h := int(dim.get("height", 0))
	var buf = raw.get("buffer")
	if w <= 0 or h <= 0 or w > AVATAR_MAX or h > AVATAR_MAX or not buf is PackedByteArray or buf.size() != w * h * 4:
		return null
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, buf)


func set_presence(key: String, value: String) -> void:
	_steam.setRichPresence(key, value)


func presence(id: int, key: String) -> String:
	if Time.get_ticks_msec() - _asked > 10000:  # présences redemandées toutes les 10 s au plus
		_asked = Time.get_ticks_msec()
		for f in friends():
			if f[2]:
				_steam.requestFriendRichPresence(f[0])
	var s := str(_steam.getFriendRichPresence(id, key))
	return s if s.length() <= PRESENCE_MAX else ""


func route(id: int) -> String:
	var info = _steam.getSessionConnectionInfo(id, true, true)
	if not info is Dictionary or int(_find(info, "connection_state")) != CONNECTED:
		return "-"
	var ping := int(_find(info, "ping"))
	return ("relais" if int(_find(info, "pop_relay")) != 0 else "DIRECT") + (" %d ms" % ping if ping > 0 else "")


func filter(id: int, text: String) -> String:
	return str(_steam.filterText(FILTER_CHAT, id, text))


func mode() -> String:
	return "Steam (App ID %d)" % _app_id


func clock() -> int:
	var t := int(_steam.getServerRealTime())
	return t if t > 0 else super()


## Valeur de key dans d ou dans un de ses sous-dictionnaires (GodotSteam les range selon les versions), 0 sinon.
static func _find(d: Dictionary, key: String) -> Variant:
	if d.has(key):
		return d[key]
	for v in d.values():
		if v is Dictionary and v.has(key):
			return v[key]
	return 0


func _on_created(result: int, id: int) -> void:
	if result != RESULT_OK:
		entered.emit(false, "NET_JOIN_FAILED")
	elif id > 0:
		lobby = id  # l'entrée suit (lobby_joined)


func _on_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if response != ENTER_OK or id <= 0:
		entered.emit(false, "NET_JOIN_FAILED")
		return
	lobby = id
	entered.emit(true, "")


func _on_member(id: int, _changed: int, _by: int, _state: int) -> void:
	if id == lobby:
		members_changed.emit()


func _on_data(_success: int, id: int, member: int) -> void:
	if id == lobby:
		data_changed.emit(0 if member == lobby else member)


func _on_chat(id: int, user: int, text: String, kind: int) -> void:
	if id == lobby and kind == CHAT_MESSAGE:
		chat.emit(user, text)


## Pas de tri sur le jeu (son identifiant varie selon le lancement) : rejoindre reste un choix du joueur, et le groupe
## d'un autre jeu est refusé à l'entrée (version).
func _on_invite(inviter: int, id: int, _game: int) -> void:
	if id > 0 and inviter > 0:
		invited.emit(inviter, id)


func _on_kicked(id: int, _admin: int, _disconnect: int) -> void:
	if id == lobby:
		lobby = 0
		lost.emit()


func _on_join_requested(id: int, _friend: int) -> void:
	if id > 0:
		join_asked.emit(id)


## « Rejoindre la partie » dans la liste d'amis (présence « connect ») : seulement « +connect_lobby <id> ».
func _on_join_game(_friend: int, command: String) -> void:
	var parts := command.strip_edges().split(" ", false)
	if parts.size() == 2 and parts[0] == "+connect_lobby" and Seating.id_of(parts[1]) > 0:
		join_asked.emit(Seating.id_of(parts[1]))


func _on_session(id: int) -> void:
	session_asked.emit(id)


func _on_presence(id: int, app: int) -> void:
	presence_changed.emit(id, app)


## Arguments facultatifs : leur nombre varie selon la version de GodotSteam.
func _on_avatar(id: int, _index := 0, _w := 0, _h := 0) -> void:
	avatar_loaded.emit(id)


func _on_persona(id: int, _flags: int) -> void:
	_names.erase(id)
	name_changed.emit(id)
