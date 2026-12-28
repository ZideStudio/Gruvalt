class_name ArAlerts
extends PanelContainer
## Notifications des lunettes RA (ArOverlay), en haut au centre : une ligne à la fois, quelques secondes. Nouveauté du
## terminal (TerminalNews.unheard : la même clé ne bipe plus près du terminal) et nouveau cours de la Bourse, pénurie
## (Shortage) annoncée à sa place (le signal du collecteur, GameState.market.news, est alors déjà donné). Tient aussi la
## pastille du non-lu (ArWallet.news).

const SHOW := 4.0  # durée d'une notification (s)
const POLL := 1.0  # écart entre deux relevés du terminal (s)
const FONT := 12

var w: MineFloor
var wallet: ArWallet
var listening := false  # module allumé : sinon rien n'est relevé, les signaux restent au terminal et au collecteur
var _queue: Array[Dictionary] = []  # {text, ore : minerai dont la flèche suit, ou ""}
var _left := 0.0
var _poll := 0.0
var _rev := -1
var _short := ""  # minerai en pénurie déjà annoncé


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ArOverlay.style())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = ArOverlay.MARGIN
	modulate.a = 0.0
	_rev = Market.rev
	_short = Shortage.ore()


func _process(delta: float) -> void:
	if not listening:
		wallet.news(false)
		_rev = Market.rev
		return
	_poll -= delta
	if _poll <= 0.0 and w.rival.is_empty():
		_poll = POLL
		if TerminalNews.unheard():
			_push(tr("AR_TERMINAL_NEWS"), "synth_terminal_news")
		wallet.news(not TerminalNews.pending().is_empty())
	if Market.rev != _rev:
		_rev = Market.rev
		if GameState.market.get("news", false) and Market.is_open():
			GameState.market.news = false
			var m := _mover()
			var short := Shortage.ore()
			if not short.is_empty() and short != _short:
				_push("%s : {ore:%s} %s" % [tr("SHORTAGE"), short, tr(Economy.mat(short).name)], "synth_market_news", short)
			else:
				_push(tr("AR_NEW_RATES") + ("" if m.is_empty() else " : {ore:%s}" % m), "synth_market_news", m)
		_short = Shortage.ore()
	_left -= delta
	if _left <= 0.0 and not _queue.is_empty():
		_show(_queue.pop_front())
	modulate.a = clampf(_left / 0.4, 0.0, 1.0) if _left < 0.4 else minf(1.0, modulate.a + delta * 6.0)


## Le minerai qui a le plus bougé (sa flèche suit la notification), "" si rien n'a bougé.
func _mover() -> String:
	var best := ""
	for m in Market.ores():
		if best.is_empty() or absf(Market.change(m)) > absf(Market.change(best)):
			best = m
	return best if not best.is_empty() and Market.change(best) != 0.0 else ""


func _push(text: String, sound: String, ore := "") -> void:
	_queue.append({"text": text, "ore": ore})
	w.sfx.ui(sound, -8.0)


func _show(n: Dictionary) -> void:
	for c in get_children():
		c.free()
	var row := UiKit.rich(self, n.text, FONT)
	for l in row.get_children():
		if l is Label:
			l.add_theme_font_size_override("font_size", UiKit.size(FONT))
	if not n.ore.is_empty():
		row.add_child(MarketChart.arrow(Market.change(n.ore), ArMarket.ARROW_P, ArMarket.ARROW_H))
	reset_size()
	_left = SHOW
