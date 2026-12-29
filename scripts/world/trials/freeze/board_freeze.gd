class_name BoardFreeze
extends Control
## Page du grand écran (Board) pendant « 1, 2, 3 soleil » (FreezeTrial, b.freeze) : sur le fond habituel de l'écran,
## le boss en 3D au milieu (BossView), de dos pendant le décompte, de face quand il regarde, sous une lueur rouge ;
## il tremble quand il a repéré le joueur. À gauche, le grand mot (chiffre en blanc, soleil et repéré en rouge) ; à
## droite, la consigne, les vies et le temps.

const SIDE := 0.96  # côté du boss, en part de la hauteur de l'écran
const RED := Color(1.0, 0.28, 0.22)
const DIM := Color(1, 1, 1, 0.7)
const LIFE := Color(1.0, 0.25, 0.18)
const LOST := Color(0.22, 0.24, 0.3)

var b: Board
var view: BossView
var _ink := Control.new()  # textes, par-dessus le boss
var _angry := false


static func build(board: Board) -> void:
	var page := BoardFreeze.new()
	page.b = board
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.screen.root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = Board._backdrop()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.view = BossView.make(board.world)
	page.add_child(page.view)
	page._ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(page._ink)
	page._ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page._ink.draw.connect(page._texts)


func _process(_delta: float) -> void:
	var ev := b.freeze
	if ev == null:
		return
	var area := _area()
	view.size = Vector2.ONE * area.y * SIDE
	view.position = (area - view.size) / 2.0
	var caught := ev.caught()
	if caught != _angry:
		_angry = caught
		view.angry(1.0 if caught else 0.4)
	view.pose(ev.view, ev.view if ev.view > 0.5 or caught else 0.0, caught)
	_ink.queue_redraw()


## La page, moins la bande du bas prise par « ÉCHEC » (BoardLost).
func _area() -> Vector2:
	return size - Vector2(0, BoardLost.room(b))


## Grand mot à gauche du boss ; à droite, consigne, vies, temps.
func _texts() -> void:
	var ev := b.freeze
	if ev == null:
		return
	var area := _area()
	var side := area.y * SIDE
	var left := (area.x - side) / 2.0
	var watching := ev.caught() or (ev.view > 0.5 and ev.step != FreezeTrial.Step.BACK)
	var big := roundi(area.y * 0.36)
	var word := tr("TRIAL_FREEZE_CAUGHT") if ev.caught() else ev.word  # en commune, repéré pendant que le boss continue
	var wide := UiKit.TITLE_FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	if wide > left * 0.94:  # « SOLEIL ! » : réduit pour tenir à gauche du boss
		big = floori(big * left * 0.94 / wide)
	var word_color := RED if watching or word == tr("TRIAL_FREEZE_SUN") else Color.WHITE
	_ink.draw_string(UiKit.TITLE_FONT, Vector2(0, area.y / 2.0 + big * 0.35), word, HORIZONTAL_ALIGNMENT_CENTER,
		left, big, word_color)
	var x := left + side + area.y * 0.06
	var width := area.x - x - area.y * 0.04
	var px := UiKit.size(roundi(area.y * 0.11))
	var hint := tr("TRIAL_FREEZE_STOP") if watching else tr("TRIAL_FREEZE_GO")
	_ink.draw_string(UiKit.TEXT_FONT, Vector2(x, area.y * 0.24), hint, HORIZONTAL_ALIGNMENT_LEFT, width, px,
		RED if watching else Color.WHITE)
	_ink.draw_string(UiKit.TEXT_FONT, Vector2(x, area.y * 0.24 + px * 1.1), tr("TRIAL_FREEZE_LINE"),
		HORIZONTAL_ALIGNMENT_LEFT, width, roundi(px * 0.8), DIM)
	if ev.lives_max > 1:
		var s := area.y * 0.08
		for i in ev.lives_max:
			var r := Rect2(Vector2(x + i * s * 1.4, area.y * 0.52), Vector2.ONE * s)
			_ink.draw_rect(r, LIFE if i < ev.lives else LOST)
	_ink.draw_string(UiKit.TITLE_FONT, Vector2(x, area.y * 0.88), RoomTrial.clock(ev.left), HORIZONTAL_ALIGNMENT_LEFT,
		width, roundi(area.y * 0.16), Color.WHITE)
