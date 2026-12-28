class_name MarketSync
extends Node
## Cours du marché, seul ou en groupe (à partir de deux : Net.social) : en groupe, un seul cours pour tous, tenu par
## l'hôte, et tout le monde y pèse. Seul ou hôte : les cycles tombent ici (Market.advance) ; l'hôte y compte les ventes
## et les minerais atteints que chaque membre lui relève (Wire.SALES, toutes les `market.report` s) et envoie les
## nouvelles cotes (Wire.MARKET) à chaque cycle et à chaque arrivée. Membre : aucun cycle à lui, il suit les cotes de
## l'hôte (seule l'amplitude reste celle de sa phase : Market.mult). L'hôte parti, le suivant reprend avec les cotes
## reçues ; hors du groupe, chacun reprend les siennes. Seule entorse, avec les épreuves communes, à la règle du réseau
## qui ne touche pas la partie : la cote est bornée (-1 à 2), un relevé aussi (WireMarket.MAX_N, MAX_PAID).

var w: MineFloor
var _reach := {}  # hôte : minerais atteints par un membre, ce cycle-ci
var _wait := 0.0


func _init(world: MineFloor) -> void:
	w = world
	name = "MarketSync"


func _ready() -> void:
	Net.received.connect(_on_message)
	Net.arrived.connect(_on_arrived)


func _process(delta: float) -> void:
	var shared := Net.social()
	if shared and not Net.host():
		_wait += delta
		if _wait >= float(Market.cfg().report):
			_wait = 0.0
			Net.send(Net.link.owner(), WireMarket.sales(Market.reached(), Market.take_sales()), true)
		return
	if Market.advance(delta, shared, _reach.keys()):
		_reach.clear()
		if shared:
			_send_all(true)


func _send_all(turn: bool) -> void:
	var b := WireMarket.rates(turn, Market.rates())
	for id in Net.members():
		Net.send(id, b, true)


func _on_arrived(id: int) -> void:
	if Net.host():
		Net.send(id, WireMarket.rates(false, Market.rates()), true)


## Net n'a laissé passer MARKET que de l'hôte, SALES que si nous le sommes.
func _on_message(_id: int, kind: int, bytes: PackedByteArray) -> void:
	if kind == Wire.MARKET:
		var r := WireMarket.read_rates(bytes)
		Market.apply(r.x, r.turn)
	elif kind == Wire.SALES and Net.host():
		var s := WireMarket.read_sales(bytes)
		for m in s.sold:
			Market.count(m, float(s.sold[m][1]), int(s.sold[m][0]))
		for m in s.reach:
			_reach[m] = true
