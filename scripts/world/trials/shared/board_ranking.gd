class_name BoardRanking
extends Control
## Page du grand écran (Board) au classement d'une épreuve commune (TrialRanking, b.ranking) : « Classement · » et le nom
## de l'épreuve, puis un tableau par niveau (TrialRanking.tables : le plus haut d'abord, puis « Classement des
## débutants » et le niveau en carrés pour chacun des autres), ses participants classés (RankingLine ; place : médaille des trois
## premiers à la place du numéro, même colonne, aucune pour qui est seul dans son tableau ; carré à la teinte de son
## hologramme, pseudo, résultat écrit par TrialScore) et son gain (+, en vert) ou sa perte (−, toute la ligne en rouge
## pour qui a perdu), en une colonne : les HEAD premières lignes fixes, le reste dans une zone qui défile seule si elle
## déborde (RankingScroll, notre ligne toujours visible). Plus de FIT lignes : notre tableau seul (sauf si nous y sommes
## seuls), son niveau en carrés à droite du titre. Pas encore fini : trois carrés-pépites qui s'allument tour à tour ;
## parti : ligne pâle, « déconnecté ». En bas à gauche, l'attente ou le décompte ; en bas à droite, PASSER (cliquable au
## réticule de loin) : fin du classement, puis lumières et récompense (RoomTrial._finish). Lignes refaites à chaque
## changement du classement. En frénésie (TrialFrenzy) : dès la deuxième épreuve, un seul tableau, le sien
## (FrenzyRanking : épreuves réussies, gain total) ; sans PASSER tant qu'une autre suit.

const FIT := 12  ## lignes (sous-titres compris) au-delà desquelles on ne garde que notre tableau
const HEAD := 3  ## premières lignes qui ne défilent jamais
const BG := Color(0.02, 0.025, 0.04)
const DOT := 0.3  ## s par carré allumé

var b: Board
var _head: VBoxContainer  ## les HEAD premières lignes
var _roll: RankingScroll  ## le reste
var _level: HBoxContainer  ## notre niveau, près du titre quand notre tableau est seul
var _foot: Label
var _dots: Array[ColorRect] = []  ## trois par ligne en attente
var _dirty := true
var _t := 0.0


static func build(board: Board) -> void:
	var page := BoardRanking.new()
	page.b = board
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.screen.root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page._build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	margin.add_child(box)
	var r := b.ranking
	var trial := "" if not r else r.table.title(self) if r.table else tr(RoomTrial.TITLES.get(r.kind, "TRIAL_TITLE"))
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 12)
	box.add_child(top)
	UiKit.title(top, "%s  ·  %s" % [tr("TRIAL_RANKING"), trial], 26).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_level = RankingLine.levels(top, r.level if r else 0, 9.0)
	_level.visible = false
	var body := VBoxContainer.new()  # une colonne centrée : tête et zone défilée alignées à gauche
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_theme_constant_override("separation", 2)
	box.add_child(body)
	_head = VBoxContainer.new()
	_head.add_theme_constant_override("separation", 2)
	body.add_child(_head)
	_roll = RankingScroll.new()
	body.add_child(_roll)
	var foot := HBoxContainer.new()
	box.add_child(foot)
	_foot = UiKit.label(foot, "", 14, UiKit.DIM)
	_foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skip := UiKit.button(foot, "  %s  " % tr("TRIAL_SKIP"), func() -> void:
		if is_instance_valid(b.ranking):
			b.ranking.skipped = true)
	skip.visible = not (r and r.brief)
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_font_size_override("font_size", UiKit.size(16))
	if r:
		r.changed.connect(_on_changed)


func _process(delta: float) -> void:
	var r := b.ranking
	if not is_instance_valid(r):
		return
	if _dirty:
		_dirty = false
		_fill(r)
	_roll.step(delta)
	_t += delta
	var lit := floori(_t / DOT) % 3
	for i in _dots.size():
		_dots[i].color = UiKit.ACCENT if i % 3 == lit else Color(UiKit.DIM, 0.35)
	var n := r.waiting()
	var foot := tr("RANK_WAITING") % n if n > 0 else tr("RANK_NEXT" if r.brief else "RANK_ENDS") % ceili(maxf(r.left(), 0.0))
	if _foot.text != foot:
		_foot.text = foot


func _on_changed() -> void:
	_dirty = true


func _fill(r: TrialRanking) -> void:
	for c in _head.get_children():
		c.free()
	_roll.clear()
	_dots.clear()
	var tables := r.pages()
	var n := tables.size() - 1  # les sous-titres comptent pour une ligne
	for t in tables:
		n += t[1].size()
	var own := tables.filter(func(t: Array) -> bool: return int(t[0]) == r.level)
	var only: bool = n > FIT and own.size() == 1 and own[0][1].size() > 1  # trop de monde : notre tableau seul
	if only:
		tables = own
		n = own[0][1].size()
	_level.visible = only
	var px := 20 if n <= 8 else (15 if n <= FIT else 13)
	for k in tables.size():
		if k > 0:
			RankingLine.subtitle(_roll.list, int(tables[k][0]), px)
		var list: Array = tables[k][1]
		for i in list.size():
			var id: int = list[i][0]
			var into: Control = _head if k == 0 and i < HEAD else _roll.list
			RankingLine.build(into, r.kind, r.line(id), list[i][1], px, id == TrialRanking.SELF, _dots)
			if id == TrialRanking.SELF and into == _roll.list:
				_roll.mine = into.get_child(-1)
				RankingLine.build(_roll.pin, r.kind, r.line(id), list[i][1], px, true, _dots)
	_roll.refilled()
