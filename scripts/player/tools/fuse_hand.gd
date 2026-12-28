class_name FuseHand
extends Node3D
## Fusible en main (fin de la phase 2), retiré du tableau électrique de la cabine (FuseBox) : celui de l'emplacement
## Player.slot (« fuse_burnt »…), redessiné quand il change ; cassé ou non, comme au tableau (FuseHolder.cartridge).
## La pose de la main appartient à ToolDeploy.

const REST := Vector3(0.3, -0.28, -0.46)  # la main dans la vue

var p: Player
var _shown := ""
var _cart: Node3D


func build(player: Player) -> void:
	p = player
	name = "FuseHand"
	visible = false
	position = REST
	rotation = Vector3(0.35, 0.5, 0.2)  # debout dans la main, un peu de biais
	_show("good")  # ToolDeploy mesure le milieu de l'outil au repos : un modèle dès le départ


func _show(fuse: String) -> void:
	if is_instance_valid(_cart):
		_cart.free()
	_shown = fuse + ("!" if fuse in GameState.broken else "")
	_cart = FuseHolder.cartridge(p.world, fuse, fuse in GameState.broken, 1)
	_cart.scale = Vector3.ONE * 1.5
	for mi in _cart.get_children():
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cart)


func _process(_delta: float) -> void:
	if not visible or not GameState.is_fuse(p.slot):
		return
	var fuse := p.slot.trim_prefix("fuse_")
	if fuse + ("!" if fuse in GameState.broken else "") != _shown:
		_show(fuse)
