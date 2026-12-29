class_name BoardLost
extends RefCounted
## « ÉCHEC » en petit, en rouge, au bas du grand écran (Board), par-dessus la page en cours, quelle qu'elle soit : perdu
## avant la fin d'une épreuve commune (RoomTrial.fail), le joueur joue encore. Rien de plus : ni pourquoi, ni la suite.
## Collé au bord du bas, dans une bande que les pages lui laissent (room) : jamais sur une consigne.

const NODE := "Lost"
const SIZE := 20
const BAND := 36.0  # hauteur de la bande (px)
const RED := Color(1.0, 0.27, 0.22)
const BACK := Color(0.02, 0.02, 0.025, 0.85)  # lisible même sur un fond rouge


## Hauteur que la page doit laisser libre en bas.
static func room(b: Board) -> float:
	return BAND if b.lost else 0.0


## Pose ou retire l'étiquette ; Board._show la repose à chaque page.
static func mark(b: Board) -> void:
	var old := b.screen.root.get_node_or_null(NODE)
	if old:
		old.free()
	if not b.lost:
		return
	var pill := PanelContainer.new()
	pill.name = NODE
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.flat(BACK, 6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	pill.add_theme_stylebox_override("panel", style)
	b.screen.root.add_child(pill)
	UiKit.label(pill, b.tr("TRIAL_LOST"), SIZE, RED)
	pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pill.offset_bottom = -1.0
