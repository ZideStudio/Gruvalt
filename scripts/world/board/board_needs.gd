class_name BoardNeeds
extends HBoxContainer
## Jauges des besoins vitaux (Needs) sur l'accueil du grand écran (BoardStatus), à droite du pseudo, petites : une icône
## et une fine barre qui monte et rougit ; l'ensemble clignote quand le besoin est critique. Un besoin pas encore éveillé
## n'apparaît pas.

const ICON := 30.0
const BAR_H := 5.0

var _slots := {}  # id -> {box, fill}
var _t := 0.0


func _init() -> void:
	add_theme_constant_override("separation", 14)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for id in Needs.IDS:
		var box := Control.new()
		box.custom_minimum_size = Vector2(ICON, ICON + BAR_H + 4)
		var icon := Icon.new(id)
		icon.size = Vector2(ICON, ICON)
		box.add_child(icon)
		var track := ColorRect.new()
		track.color = Color(1, 1, 1, 0.14)
		track.position = Vector2(0, ICON + 4)
		track.size = Vector2(ICON, BAR_H)
		box.add_child(track)
		var fill := ColorRect.new()
		fill.position = track.position
		fill.size = Vector2(0, BAR_H)
		box.add_child(fill)
		add_child(box)
		_slots[id] = {"box": box, "fill": fill}


func _process(delta: float) -> void:
	_t += delta
	for id in Needs.IDS:
		var s: Dictionary = _slots[id]
		var box: Control = s.box
		box.visible = Needs.unlocked(id)
		if not box.visible:
			continue
		var lv := Needs.level(id)
		var fill: ColorRect = s.fill
		fill.size.x = ICON * lv
		fill.color = IconNeeds.COLORS[id].lerp(Color(0.95, 0.15, 0.1), lv)
		box.modulate.a = 0.4 + 0.6 * absf(sin(_t * 5.0)) if Needs.is_critical(id) else 0.9
