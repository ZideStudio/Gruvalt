class_name ToolBar
extends Control
## Barre d'outils du HUD, en bas au centre : un emplacement par outil sur soi (GameState.carried), dans l'ordre de
## GameState.tools (réglé dans l'inventaire), sur un léger arc comme posés sur un cylindre : les côtés un peu plus
## hauts, plus petits et tournés vers le centre. Chaque outil garde son emplacement : jeté, il s'efface en rétrécissant
## et les autres glissent se resserrer ; ramassé, il apparaît à sa place pendant qu'ils s'écartent. Barre de l'outil en
## main allumée (ToolSlot).

const ICON := 30.0
const STEP := 52.0  # écart entre deux emplacements
const LIFT := 5.0  # montée des côtés, en px par emplacement d'écart (au carré)
const TILT := 0.07  # rotation des côtés (rad)
const SHRINK := 0.06  # réduction des côtés
const SLIDE := 0.22  # glissement vers une nouvelle place (s)
const POP := 0.6  # taille d'un emplacement qui apparaît ou s'efface

var slots: Array[ToolSlot] = []  # un par outil, dans l'ordre de GameState.TOOLS
var _ids := []
var _tool := -1
var _slot := ""
var _laid := false  # première disposition faite (sans animation)
var _dirty := true  # outils sur soi changés (GameState.tools_changed) : à redisposer
var _tweens := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t in GameState.SLOT_IDS:
		var s := ToolSlot.new(ICON)
		s.show_tool(t)
		s.visible = false
		add_child(s)
		slots.append(s)
	GameState.tools_changed.connect(func(): _dirty = true)


## Place de l'emplacement i sur n, centrés sur x = 0 (bas du parent : y = 0) : [position, rotation, échelle].
static func spot(i: int, n: int, size: Vector2, step: float, lift: float, tilt: float, shrink: float) -> Array:
	var d := i - (n - 1) / 2.0
	return [Vector2(d * step - size.x / 2, -size.y - lift * d * d), -d * tilt, 1.0 - shrink * absf(d)]


## Place les n premiers emplacements sur l'arc (les autres cachés), sans animation.
static func arc(list: Array, n: int, step: float, lift: float, tilt: float, shrink: float) -> void:
	for i in list.size():
		var s: Control = list[i]
		s.visible = i < n
		var p := spot(i, n, s.size, step, lift, tilt, shrink)
		s.position = p[0]
		s.rotation = p[1]  # suit la tangente de l'arc (côtés relevés)
		s.scale = Vector2.ONE * p[2]


func _process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		var ids := GameState.tool_slots()
		if ids != _ids:
			_ids = ids
			_tool = -1
			_slot = "?"
			_layout(not _laid)
			_laid = true
	var player := (get_parent() as Hud).player
	if player.tool != _tool or player.slot != _slot:
		_tool = player.tool
		_slot = player.slot
		for s in slots:  # des paninis : seul celui en main s'allume
			s.light(_ids.has(s.id) and Player.tool_of(s.id) == _tool and (not GameState.is_snack(s.id) or s.id == _slot))


## Chaque emplacement rejoint sa place (now : d'un coup) ; celui d'un outil quitté s'efface.
func _layout(now: bool) -> void:
	for s in slots:
		if _tweens.has(s):
			_tweens[s].kill()
			_tweens.erase(s)
		var i := _ids.find(s.id)
		if i < 0:
			if now or not s.visible:
				s.visible = false
				continue
			var out := _tween(s)
			out.tween_property(s, "modulate:a", 0.0, SLIDE)
			out.tween_property(s, "scale", Vector2.ONE * POP, SLIDE)
			out.chain().tween_callback(s.hide)
			continue
		var p := spot(i, _ids.size(), s.size, STEP, LIFT, TILT, SHRINK)
		if now or not s.visible:  # il apparaît à sa place, petit et transparent (d'un coup au lancement)
			s.visible = true
			s.position = p[0]
			s.rotation = p[1]
			s.scale = Vector2.ONE * p[2] * (1.0 if now else POP)
			s.modulate.a = 1.0 if now else 0.0
			if now:
				continue
		var t := _tween(s)
		t.tween_property(s, "position", p[0], SLIDE)
		t.tween_property(s, "rotation", p[1], SLIDE)
		t.tween_property(s, "scale", Vector2.ONE * p[2], SLIDE)
		t.tween_property(s, "modulate:a", 1.0, SLIDE)


func _tween(s: ToolSlot) -> Tween:
	var t := s.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tweens[s] = t
	return t
