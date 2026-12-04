class_name MicrowaveDoor
extends StaticBody3D
## Corps de la porte du micro-ondes (Microwave), qui tourne avec elle : c'est elle que le réticule vise pour l'ouvrir ou la
## refermer, à E comme au clic (calque 1 : le seul que voit E, PlayerUse ; ouverte, elle arrête aussi le joueur).

var oven: Microwave


func _init() -> void:
	collision_layer = 1
	collision_mask = 0


func grab() -> void:
	oven.door_grab()


func release() -> void:
	oven.door_release()


func usable() -> bool:
	return oven.door_usable()


func hint() -> String:
	return oven.door_hint()
