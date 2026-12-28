class_name ToolboxLid
extends StaticBody3D
## Couvercle de la caisse à outils (Toolbox), son propre corps (calque 1) : fermé, il cache le tournevis au rayon de
## visée. Origine sur la charnière, au dos ; tout passe à la caisse, qui le fait suivre la vue.

var box: Toolbox


func grab() -> void:
	box.grab()


func release() -> void:
	box.release()


func usable() -> bool:
	return box.usable()


func hint() -> String:
	return box.hint()
