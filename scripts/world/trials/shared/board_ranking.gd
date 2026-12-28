class_name BoardRanking
extends Control
## Page du grand écran (Board) au classement d'une épreuve commune (TrialRanking, b.ranking) : « Classement · » et le nom
## de l'épreuve, puis un tableau par niveau (TrialRanking.tables : le plus haut d'abord, puis « Classement des
## débutants » et le niveau en carrés pour chacun des autres), ses participants classés (RankingLine ; place : médaille des trois
## premiers à la place du numéro, même colonne, aucune pour qui est seul dans son tableau ; carré à la teinte de son
## hologramme, pseudo, résultat écrit par TrialScore), en colonnes de COLUMN lignes, et son gain (+, en vert) ou sa
## perte (−, toute la ligne en rouge pour qui a perdu). Pas encore fini : trois carrés-pépites qui s'allument tour à tour ;
## parti : ligne pâle, « déconnecté ». En bas à gauche, l'attente ou le décompte ; en bas à droite, PASSER (cliquable au
## réticule de loin) : fin du classement, puis lumières et récompense (RoomTrial._finish). Lignes refaites à chaque
## changement du classement.

const COLUMN := 15
const BG := Color(0.02, 0.025, 0.04)
const DOT := 0.3  ## s par carré allumé

var b: Board
var _body: VBoxContainer  ## les tableaux, l'un sous l'autre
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
	var trial := tr(RoomTrial.TITLES.get(r.kind, "TRIAL_TITLE")) if r else ""
	var title := UiKit.title(box, "%s  ·  %s" % [tr("TRIAL_RANKING"), trial], 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body = VBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 4)
	box.add_child(_body)
	var foot := HBoxContainer.new()
	box.add_child(foot)
	_foot = UiKit.label(foot, "", 14, UiKit.DIM)
	_foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skip := UiKit.button(foot, "  %s  " % tr("TRIAL_SKIP"), func() -> void:
		if is_instance_valid(b.ranking):
			b.ranking.skipped = true)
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
	_t += delta
	var lit := floori(_t / DOT) % 3
	for i in _dots.size():
		_dots[i].color = UiKit.ACCENT if i % 3 == lit else Color(UiKit.DIM, 0.35)
	var n := r.waiting()
	var foot := tr("RANK_WAITING") % n if n > 0 else tr("RANK_ENDS") % ceili(maxf(r.left(), 0.0))
	if _foot.text != foot:
		_foot.text = foot


func _on_changed() -> void:
	_dirty = true


func _fill(r: TrialRanking) -> void:
	for c in _body.get_children():
		c.free()
	_dots.clear()
	var tables := r.tables()
	var n := tables.size() - 1  # les sous-titres comptent pour une ligne
	for t in tables:
		n += t[1].size()
	var px := 20 if n <= 8 else (15 if n <= COLUMN else 13)
	for k in tables.size():
		if k > 0:
			RankingLine.subtitle(_body, int(tables[k][0]), px)
		var cols := HBoxContainer.new()
		cols.alignment = BoxContainer.ALIGNMENT_CENTER
		cols.add_theme_constant_override("separation", 48)
		_body.add_child(cols)
		var list: Array = tables[k][1]
		var col: VBoxContainer
		for i in list.size():
			if i % COLUMN == 0:
				col = VBoxContainer.new()
				col.add_theme_constant_override("separation", 2)
				cols.add_child(col)
			var id: int = list[i][0]
			RankingLine.build(col, r.kind, r.rows[id], list[i][1], px, id == TrialRanking.SELF, _dots)
