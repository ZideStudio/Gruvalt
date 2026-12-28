class_name MarketSync
extends Node
## Horloge des cours du marché (Market), seul ou en groupe (à partir de deux : Net.social). En groupe, les cours de tous
## changent au même moment, au signal de l'hôte (Wire.MARKET : à chaque cycle, et à celui qui arrive) ; les valeurs, les
## ventes et les pénuries restent à chacun : rien d'autre ne passe par le réseau. L'hôte parti, le suivant continue
## la même horloge, que chacun tient à jour ; hors du groupe, chacun garde la sienne.

var w: MineFloor
var _since := INF  # depuis le dernier cycle (s), dans ce groupe


func _init(world: MineFloor) -> void:
	w = world
	name = "MarketSync"
	process_mode = Node.PROCESS_MODE_ALWAYS  # l'hôte en pause (chargement) donne quand même le signal aux autres


func _ready() -> void:
	Net.received.connect(_on_message)
	Net.arrived.connect(_on_arrived)
	Net.group_changed.connect(func() -> void: _since = INF)


func _process(delta: float) -> void:
	var group := Net.social()
	if not group and (get_tree().paused or not Market.is_open()):
		return
	_since += delta
	if not Market.advance(delta, not group or Net.host()):
		return
	_since = 0.0
	_explain()
	if group:
		for id in Net.members():
			_send(id, true)


func _send(id: int, turn: bool) -> void:
	Net.send(id, WireMarket.clock(turn, float(GameState.market.get("t", 0.0))), true)


func _on_arrived(id: int) -> void:
	if Net.host():
		_send(id, false)


## Net n'a laissé passer MARKET que de l'hôte.
func _on_message(_id: int, kind: int, bytes: PackedByteArray) -> void:
	if kind != Wire.MARKET:
		return
	var c := WireMarket.read_clock(bytes)
	if c.turn:
		if _since < float(Market.cfg().cycle) / 2.0:
			return  # un hôte ne peut pas faire défiler nos cours
		_since = 0.0
	Market.align(c.at, c.turn)
	_explain()


## La première pénurie a sa carte (une fois par joueur).
func _explain() -> void:
	if not Shortage.ore().is_empty():
		InfoTips.shortage(w)
