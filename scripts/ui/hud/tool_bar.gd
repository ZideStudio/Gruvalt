class_name ToolBar
extends Control
## Barre d'outils du HUD, en bas au centre : les outils débloqués dans l'ordre des emplacements (GameState.tools,
## réglé dans l'inventaire), sur un léger arc comme posés sur un cylindre : les côtés un peu plus hauts, plus petits
## et tournés vers le centre. Barre de l'outil en main allumée (ToolSlot).

const ICON := 30.0
const STEP := 52.0  # écart entre deux emplacements
const LIFT := 5.0  # montée des côtés, en px par emplacement d'écart (au carré)
const TILT := 0.07  # rotation des côtés (rad)
const SHRINK := 0.06  # réduction des côtés

var slots: Array[ToolSlot] = []
var _ids := []
var _tool := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in GameState.TOOLS.size():
		var s := ToolSlot.new(ICON)
		add_child(s)
		slots.append(s)


## Place les n premiers emplacements sur l'arc, centrés sur x = 0 (bas du parent : y = 0).
static func arc(list: Array, n: int, step: float, lift: float, tilt: float, shrink: float) -> void:
	for i in list.size():
		var s: Control = list[i]
		s.visible = i < n
		var d := i - (n - 1) / 2.0
		s.position = Vector2(d * step - s.size.x / 2, -s.size.y - lift * d * d)
		s.rotation = -d * tilt  # suit la tangente de l'arc (côtés relevés)
		s.scale = Vector2.ONE * (1.0 - shrink * absf(d))


func _process(_delta: float) -> void:
	var ids := GameState.tool_slots()
	if ids != _ids:
		_ids = ids
		_tool = -1
		for i in slots.size():
			slots[i].show_tool(ids[i] if i < ids.size() else "")
		arc(slots, ids.size(), STEP, LIFT, TILT, SHRINK)
	var held: int = (get_parent() as Hud).player.tool
	if held != _tool:
		_tool = held
		for s in slots:
			s.light(s.id != "" and Player.TOOL_IDS[s.id] == _tool)
