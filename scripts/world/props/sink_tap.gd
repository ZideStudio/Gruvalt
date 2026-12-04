class_name SinkTap
extends StaticBody3D
## Corps du robinet de l'évier (WaterTap) : E dessus remplit la vasque ; la vasque, elle, sert à boire (calque 1 : le
## seul que voit E, PlayerUse).

var sink: WaterTap


func _init() -> void:
	collision_layer = 1
	collision_mask = 0


func interact() -> void:
	sink.fill()


func usable() -> bool:
	return sink.tap_usable()


func hint() -> String:
	return sink.tap_hint()
