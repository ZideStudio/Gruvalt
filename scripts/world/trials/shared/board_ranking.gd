class_name BoardRanking
extends Control
## Page du grand écran (Board) au classement d'une épreuve commune (TrialRanking, b.ranking) : le nom de l'épreuve, puis
## les participants classés (place, carré à la teinte de son hologramme, pseudo, résultat écrit par TrialScore), en
## colonnes de COLUMN lignes (30 joueurs : deux), et son gain (+, en vert) ou sa perte (−, toute la ligne en rouge pour
## qui a perdu). Pas encore fini : trois carrés-pépites qui s'allument tour à tour ;
## parti : ligne pâle, « déconnecté ». En bas à gauche, l'attente ou le décompte ; en bas à droite, PASSER (cliquable au
## réticule de loin) : fin du classement, puis lumières et récompense (RoomTrial._finish). Lignes refaites à chaque
## changement du classement.

const COLUMN := 15
const BG := Color(0.02, 0.025, 0.04)
const DOT := 0.3  ## s par carré allumé
const PALE := Color(0.4, 0.41, 0.43)
const WON := Color(0.45, 0.95, 0.5)
const LOST := Color(0.95, 0.45, 0.4)

var b: Board
var _cols: HBoxContainer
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
	var title := UiKit.title(box, "%s  ·  %s" % [trial, tr("TRIAL_RANKING")], 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cols = HBoxContainer.new()
	_cols.alignment = BoxContainer.ALIGNMENT_CENTER
	_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cols.add_theme_constant_override("separation", 48)
	box.add_child(_cols)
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
	for c in _cols.get_children():
		c.free()
	_dots.clear()
	var list := r.standings()
	var px := 20 if list.size() <= 8 else (15 if list.size() <= COLUMN else 13)
	var col: VBoxContainer
	for i in list.size():
		if i % COLUMN == 0:
			col = VBoxContainer.new()
			col.add_theme_constant_override("separation", 2)
			_cols.add_child(col)
		_line(col, r, list[i][0], list[i][1], px)


## Une ligne : place, carré à sa teinte, pseudo (le nôtre en couleur), puis son résultat et son gain, l'attente ou
## « déconnecté ». Perdu : toute la ligne en rouge.
func _line(col: VBoxContainer, r: TrialRanking, id: int, place: int, px: int) -> void:
	var d: Dictionary = r.rows[id]
	var lost: bool = d.done and not d.won
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var at := UiKit.label(row, "%d." % place if place > 0 else "", px, LOST if lost else UiKit.TEXT)
	at.custom_minimum_size.x = UiKit.size(px) * 1.4
	at.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var sq := _square(row, d.tint.darkened(0.5) if d.gone else d.tint, UiKit.size(px) * 0.55)
	sq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ink := LOST if lost else UiKit.ACCENT if id == TrialRanking.SELF else PALE if d.gone else UiKit.TEXT
	var who := UiKit.label(row, d.name, px, ink)
	who.custom_minimum_size.x = UiKit.size(px) * 8.0
	who.clip_text = true
	if d.done:
		var score := UiKit.label(row, TrialScore.text(r.kind, d.won, d.score), px, LOST if lost else UiKit.TEXT)
		score.custom_minimum_size.x = UiKit.size(px) * 6.5  # les gains en colonne
		var stake: float = d.stake
		UiKit.label(row, ("+" if stake > 0.0 else "") + UiKit.money(stake), px, LOST if lost else WON)
		var bill := UiKit.icon(row, "bill", roundi(UiKit.size(px) * 0.85))
		bill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif d.gone:
		UiKit.label(row, tr("RANK_GONE"), px, PALE)
	else:
		for k in 3:
			var dot := _square(row, UiKit.DIM, UiKit.size(px) * 0.35)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_dots.append(dot)


static func _square(row: Control, c: Color, side: float) -> ColorRect:
	var sq := ColorRect.new()
	sq.color = c
	sq.custom_minimum_size = Vector2.ONE * side
	sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sq)
	return sq
