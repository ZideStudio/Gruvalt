class_name LocalLink
extends NetLink
## Transport de développement : plusieurs instances du jeu sur cette machine (argument --net=local, éditeur seulement :
## jamais dans un export ; Debug > Customize Run Instances). La première écoute sur 127.0.0.1 et tient le groupe,
## toujours ouvert : les autres s'y branchent d'elles-mêmes. Elle relaie messages et chat, garde les données du groupe
## et des membres. Identifiants 1 (elle, l'hôte), 2, 3… ; pseudos « Local n ».

const PORT := 47110
const EVENTS := 256  ## évènements ENet traités au plus par image
enum Op { WELCOME, MEMBERS, DATA, MEMBER_DATA, TO, FROM, SAY, SAID }

var _host := ENetConnection.new()
var _server := false
var _up: ENetPacketPeer  ## (instance cliente) liaison vers la première
var _peers := {}  ## (première instance) id -> ENetPacketPeer
var _members: Array[int] = []
var _data := {}  ## données du groupe
var _mdata := {}  ## id -> {clé: valeur}
var _inbox := []  ## [[expéditeur, octets], …]
var _next := 2
var _announce := false  ## entrée à signaler à la première relève (start ne peut pas émettre : Net n'est pas prêt)
var _gone := false  ## parti : l'hôte ENet est détruit


func start() -> String:
	var probe := PacketPeerUDP.new()  # port pris : une autre instance tient le groupe (ENet l'écrirait en erreur)
	var free := probe.bind(PORT, "127.0.0.1") == OK
	probe.close()
	if free and _host.create_host_bound("127.0.0.1", PORT, Seating.MAX, 1) == OK:
		_server = true
		me = 1
		lobby = 1
		_members = [1]
		_announce = true
		return ""
	_host = ENetConnection.new()
	if _host.create_host(1, 1) != OK:
		return "NET_NO_STEAM"
	_up = _host.connect_to_host("127.0.0.1", PORT, 1)
	return "" if _up else "NET_NO_STEAM"


func poll() -> void:
	if _gone:
		return
	if _announce:
		_announce = false
		entered.emit(true, "")
	for _k in EVENTS:
		var ev := _host.service()
		var kind: int = ev[0]
		if kind == ENetConnection.EVENT_NONE or kind == ENetConnection.EVENT_ERROR:
			return
		var peer: ENetPacketPeer = ev[1]
		if kind == ENetConnection.EVENT_CONNECT and _server:
			_welcome(peer)
		elif kind == ENetConnection.EVENT_DISCONNECT:
			if _server:
				_drop(peer)
			else:
				lobby = 0
				lost.emit()
		elif kind == ENetConnection.EVENT_RECEIVE:
			_read(peer, peer.get_packet())


func receive(max_count: int) -> Array:
	var out := _inbox.slice(0, max_count)
	_inbox = _inbox.slice(max_count)
	return out


func send(to: int, bytes: PackedByteArray, _reliable: bool) -> bool:
	if not lobby or to == me:
		return false
	if _server:
		if not _peers.has(to):
			return false
		_out(_peers[to], Op.FROM, _u32(me) + bytes)
	else:
		_out(_up, Op.TO, _u32(to) + bytes)
	return true


## Départ définitif de l'instance (relancer le jeu pour revenir).
func leave() -> void:
	if not _gone:
		_gone = true
		for p in ([_up] if _up else _peers.values()):
			p.peer_disconnect_now()  # prévient tout de suite, sans attendre la fin du délai d'ENet
		_host.flush()
		_host.destroy()
	lobby = 0


func members() -> Array[int]:
	var out: Array[int] = []
	if lobby:
		out.assign(_members)
	return out


func owner() -> int:
	return 1 if lobby else 0


func data(key: String) -> String:
	return str(_data.get(key, ""))


func set_data(key: String, value: String) -> void:
	if _server:  # seule la première instance tient le groupe
		_data[key] = value
		_all(Op.DATA, _text(key) + _text(value))
		data_changed.emit(0)


func member_data(id: int, key: String) -> String:
	return str(_mdata.get(id, {}).get(key, ""))


func set_member_data(key: String, value: String) -> void:
	_store(me, key, value)
	if _server:
		_all(Op.MEMBER_DATA, _u32(me) + _text(key) + _text(value))
	elif _up:
		_out(_up, Op.MEMBER_DATA, _u32(0) + _text(key) + _text(value))


func say(text: String) -> bool:
	if _server:
		_said(me, text)
	elif _up:
		_out(_up, Op.SAY, _text(text))
	return true


func name_of(id: int) -> String:
	return "Local %d" % id


func route(_id: int) -> String:
	return "local"


func mode() -> String:
	return "local (instance %s)" % ("hôte" if _server else str(me))


## (première instance) Une instance arrive : son identifiant, puis tout l'état du groupe.
func _welcome(peer: ENetPacketPeer) -> void:
	if _members.size() >= Seating.MAX:
		peer.peer_disconnect()
		return
	var id := _next
	_next += 1
	_peers[id] = peer
	peer.set_meta("id", id)
	_members.append(id)
	for key in _data:
		_out(peer, Op.DATA, _text(key) + _text(_data[key]))
	for m in _mdata:
		for key in _mdata[m]:
			_out(peer, Op.MEMBER_DATA, _u32(m) + _text(key) + _text(_mdata[m][key]))
	_all(Op.MEMBERS, _ids())
	_out(peer, Op.WELCOME, _u32(id))  # en dernier : elle a tout l'état du groupe quand elle y « entre »
	members_changed.emit()


func _drop(peer: ENetPacketPeer) -> void:
	var id: int = peer.get_meta("id", 0)
	_peers.erase(id)
	_members.erase(id)
	_mdata.erase(id)
	_all(Op.MEMBERS, _ids())
	members_changed.emit()


func _read(peer: ENetPacketPeer, b: PackedByteArray) -> void:
	if b.is_empty():
		return
	var r := Reader.new(b)
	var from: int = peer.get_meta("id", 0) if _server else 1
	match b[0]:
		Op.WELCOME:
			me = r.u32()
			lobby = 1
			entered.emit(true, "")
		Op.MEMBERS:
			_members.clear()
			for _k in mini(r.u8(), Seating.MAX):
				_members.append(r.u32())
			members_changed.emit()
		Op.DATA:
			var key := r.text()
			var value := r.text()
			if not _server and r.ok:
				_data[key] = value
				data_changed.emit(0)
		Op.MEMBER_DATA:
			var id := r.u32()
			var mkey := r.text()
			var mvalue := r.text()
			if not r.ok:
				return
			if _server:  # un client ne parle que pour lui
				_store(from, mkey, mvalue)
				_all(Op.MEMBER_DATA, _u32(from) + _text(mkey) + _text(mvalue))
			else:
				_store(id, mkey, mvalue)
		Op.TO:
			var to := r.u32()
			var bytes := r.rest()
			if to == me:
				_inbox.append([from, bytes])
			elif _peers.has(to):
				_out(_peers[to], Op.FROM, _u32(from) + bytes)
		Op.FROM:
			var sender := r.u32()
			_inbox.append([sender, r.rest()])
		Op.SAY:
			if _server:
				_said(from, r.text())
		Op.SAID:
			var who := r.u32()
			chat.emit(who, r.text())


func _store(id: int, key: String, value: String) -> void:
	if not _mdata.has(id):
		_mdata[id] = {}
	_mdata[id][key] = value
	data_changed.emit(id)


func _said(id: int, text: String) -> void:
	_all(Op.SAID, _u32(id) + _text(text))
	chat.emit(id, text)


func _ids() -> PackedByteArray:
	var b := PackedByteArray([_members.size()])
	for id in _members:
		b.append_array(_u32(id))
	return b


func _all(op: int, body: PackedByteArray) -> void:
	for id in _peers:
		_out(_peers[id], op, body)


func _out(peer: ENetPacketPeer, op: int, body: PackedByteArray) -> void:
	peer.send(0, PackedByteArray([op]) + body, ENetPacketPeer.FLAG_RELIABLE)


static func _u32(v: int) -> PackedByteArray:
	var b := PackedByteArray([0, 0, 0, 0])
	b.encode_u32(0, v & 0xFFFFFFFF)
	return b


static func _text(s: String) -> PackedByteArray:
	var raw := s.to_utf8_buffer().slice(0, 4096)
	var b := PackedByteArray([0, 0])
	b.encode_u16(0, raw.size())
	return b + raw


## Lecture bornée d'un paquet local : jamais hors du paquet (ok devient faux, valeurs nulles).
class Reader:
	var b: PackedByteArray
	var at := 1
	var ok := true

	func _init(bytes: PackedByteArray) -> void:
		b = bytes

	func u8() -> int:
		if at + 1 > b.size():
			ok = false
			return 0
		at += 1
		return b[at - 1]

	func u32() -> int:
		if at + 4 > b.size():
			ok = false
			return 0
		at += 4
		return b.decode_u32(at - 4)

	func text() -> String:
		if at + 2 > b.size() or at + 2 + b.decode_u16(at) > b.size():
			ok = false
			return ""
		var n := b.decode_u16(at)
		at += 2 + n
		return b.slice(at - n, at).get_string_from_utf8()

	func rest() -> PackedByteArray:
		return b.slice(at)
