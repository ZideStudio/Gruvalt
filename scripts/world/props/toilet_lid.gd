class_name ToiletLid
extends StaticBody3D
## Corps de la lunette des toilettes (Toilet), qui tourne avec elle : c'est elle que le réticule vise pour la relever ou
## la rabattre (calque 1 : le seul que voit E, PlayerUse) ; la cuvette, elle, sert à s'asseoir.

var seat: Toilet


func _init() -> void:
	collision_layer = 1
	collision_mask = 0


func grab() -> void:
	seat.lid_grab()


func release() -> void:
	seat.lid_release()


func usable() -> bool:
	return seat.lid_usable()


func hint() -> String:
	return seat.lid_hint()
