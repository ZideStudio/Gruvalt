class_name NetGuard
extends RefCounted
## Garde-fou par joueur (multijoueur) : débit de messages et d'octets, chat à part (seaux de jetons) ; paquets
## refusés comptés, sourdine pour la session au-delà de STRIKES. La sourdine survit à un départ : revenir dans le
## groupe ne l'efface pas. Statistiques pour la console (`net`).

const RATE := 120.0  ## messages par seconde, en régime (pose, pépites, grille, statut…)
const BYTES := 48000.0  ## octets par seconde
const BURST := 2.0  ## réserve : deux secondes de débit
const CHAT_RATE := 1.0  ## messages de chat par seconde
const CHAT_BURST := 3.0
const STRIKES := 300  ## paquets refusés avant la sourdine

var _peers := {}  ## id -> seaux et compteurs
var traffic := {}  ## type de message (Wire) -> [reçus, octets reçus, envoyés, octets envoyés] : console `net spectate`
var _muted := {}  ## id -> vrai : en sourdine pour la session


## Vrai si le message de id (size octets) passe ; il consomme alors sa part, sinon il est compté comme refusé.
func allow(id: int, size: int) -> bool:
	var p := _peer(id)
	_refill(p)
	if _muted.has(id) or p.msg < 1.0 or p.bytes < size:
		drop(id)
		return false
	p.msg -= 1.0
	p.bytes -= size
	p.rx += size
	return true


## Chat : un message par seconde, trois d'affilée au plus (pour soi aussi, à l'envoi).
func allow_chat(id: int) -> bool:
	var p := _peer(id)
	_refill(p)
	if _muted.has(id) or p.chat < 1.0:
		return false
	p.chat -= 1.0
	return true


## Paquet refusé (débit, mal formé, inattendu) ; trop d'écarts : sourdine pour la session.
func drop(id: int) -> void:
	var p := _peer(id)
	p.dropped += 1
	if p.dropped >= STRIKES:
		_muted[id] = true


func sent(id: int, size: int, kind := 0) -> void:
	_peer(id).tx += size
	count(kind, size, true)


## Trafic par type de message, reçu (bien formé) ou envoyé.
func count(kind: int, size: int, out: bool) -> void:
	if not traffic.has(kind):
		traffic[kind] = PackedInt64Array([0, 0, 0, 0])
	var t: PackedInt64Array = traffic[kind]
	var at := 2 if out else 0
	t[at] += 1
	t[at + 1] += size
	traffic[kind] = t


func mute(id: int, on: bool) -> void:
	if on:
		_muted[id] = true
	else:
		_muted.erase(id)


func muted(id: int) -> bool:
	return _muted.has(id)


## Membre parti : ses seaux et compteurs sont oubliés (pas sa sourdine).
func forget(id: int) -> void:
	_peers.erase(id)


func stats(id: int) -> Dictionary:
	return _peer(id).duplicate()


func _peer(id: int) -> Dictionary:
	if not _peers.has(id):
		_peers[id] = {"msg": RATE * BURST, "bytes": BYTES * BURST, "chat": CHAT_BURST, "at": _now(), "rx": 0, "tx": 0,
			"dropped": 0}
	return _peers[id]


func _refill(p: Dictionary) -> void:
	var now := _now()
	var dt := clampf(now - p.at, 0.0, BURST)
	p.at = now
	p.msg = minf(p.msg + dt * RATE, RATE * BURST)
	p.bytes = minf(p.bytes + dt * BYTES, BYTES * BURST)
	p.chat = minf(p.chat + dt * CHAT_RATE, CHAT_BURST)


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
