class_name NetLink
extends RefCounted
## Transport du multijoueur, vu par Net : Steam (SteamLink) ou instances locales de l'éditeur (LocalLink). Un groupe
## (lobby) : ses données (écrites par l'hôte seul), celles de chaque membre (chacun les siennes), un chat, et des
## messages directs entre deux membres. Rien n'y est filtré : c'est le rôle de Net.

signal entered(ok: bool, reason: String)  ## groupe créé ou rejoint (ok), ou échec (raison : clé de traduction)
signal lost  ## groupe perdu sans l'avoir quitté (exclu par Steam, serveur local fermé)
signal members_changed  ## arrivée ou départ d'un membre
signal data_changed(id: int)  ## données du groupe (id = 0) ou d'un membre
signal chat(id: int, text: String)  ## message de chat brut, le sien compris
signal session_asked(id: int)  ## un membre veut nous écrire : Net accepte ou non
signal invited(inviter: int, lobby: int)  ## invitation reçue dans le jeu
signal join_asked(lobby: int)  ## invitation acceptée hors du jeu (Steam) : on rejoint
signal name_changed(id: int)
signal presence_changed(friend: int, app: int)  ## présence d'un ami changée (ses parties ouvertes)
signal avatar_loaded(id: int)  ## avatar de id arrivé de Steam (avatar le rend alors)

var me := 0  ## notre identifiant
var lobby := 0  ## groupe en cours, 0 : aucun
var detail := ""  ## raison précise d'un échec de start (console `net`), en clair


## Fermeture du jeu : tout quitter et s'arrêter tant que le moteur vit encore.
func shutdown() -> void:
	leave()


## Compte connecté au réseau (Steam en ligne, pas hors connexion) : le multijoueur automatique peut chercher.
func logged_on() -> bool:
	return false


## Démarre le transport ; texte de l'échec, vide si tout va bien.
func start() -> String:
	return "NET_NO_STEAM"


func poll() -> void:
	pass


## Messages reçus, max_count au plus : [[expéditeur, octets], …] (expéditeur 0 : illisible).
func receive(_max_count: int) -> Array:
	return []


func send(_to: int, _data: PackedByteArray, _reliable: bool) -> bool:
	return false


func accept(_id: int) -> void:
	pass


func close(_id: int) -> void:
	pass


## Échec par défaut (transport local : son groupe existe dès le départ, et ne se rejoint plus une fois quitté).
func create(_open: bool) -> void:
	entered.emit(false, "NET_JOIN_FAILED")


func join(_lobby: int) -> void:
	entered.emit(false, "NET_JOIN_FAILED")


func leave() -> void:
	lobby = 0


func set_open(_open: bool) -> void:
	pass


## Groupe ouvert : nos amis peuvent le rejoindre depuis leur liste d'amis ou notre menu (présence Steam « connect »,
## et mark, la version du jeu, pour ne montrer que les parties où l'on peut entrer).
func advertise(_on: bool, _mark := "") -> void:
	pass


## Parties ouvertes de nos amis en ligne : [[ami, groupe], …].
func open_games(_mark: String) -> Array:
	return []


## Joueurs d'une autre partie (sa donnée `j`, lue de loin), vide tant qu'on ne les sait pas.
func members_of(_game: int) -> Array[int]:
	return []


## Hôte : cède sa place à id.
func set_owner(_id: int) -> bool:
	return false


func invite(_id: int) -> bool:
	return false


## Fenêtre d'invitation de Steam (overlay).
func invite_dialog() -> void:
	pass


## Membres du groupe, nous compris (Seating.MAX au plus).
func members() -> Array[int]:
	return []


func owner() -> int:
	return 0


func data(_key: String) -> String:
	return ""


func set_data(_key: String, _value: String) -> void:
	pass


func member_data(_id: int, _key: String) -> String:
	return ""


func set_member_data(_key: String, _value: String) -> void:
	pass


func say(_text: String) -> bool:
	return false


## Pseudo nettoyé (SafeText) ; vide s'il est encore inconnu.
func name_of(_id: int) -> String:
	return ""


## Amis : [[id, pseudo, en ligne], …], ceux en ligne d'abord.
func friends() -> Array:
	return []


## Petit avatar de id (32 px), vérifié ; null tant qu'il manque (avatar_loaded suivra s'il arrive).
func avatar(_id: int) -> Image:
	return null


## Notre présence lue par nos amis (clé -> texte court), vide : retirée.
func set_presence(_key: String, _value: String) -> void:
	pass


## Présence d'un ami (texte brut, à lire strictement), redemandée de temps en temps.
func presence(_id: int, _key: String) -> String:
	return ""


## Chemin de la connexion avec id (console) : relais, ping.
func route(_id: int) -> String:
	return ""


## Texte filtré selon les réglages du joueur (grossièretés…).
func filter(_id: int, text: String) -> String:
	return text


func mode() -> String:
	return ""


## Horloge commune du groupe (s, temps Unix) : celle des serveurs Steam, sinon celle de la machine (instances locales).
func clock() -> int:
	return int(Time.get_unix_time_from_system())
