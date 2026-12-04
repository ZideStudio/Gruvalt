class_name MicrowaveFood
extends Node3D
## Commande du micro-ondes (Microwave) : le bouton orange envoie une livraison (un bloc descend dans le tuyau comme
## celui du collecteur), porte verrouillée fermée ; prêt, la lumière s'allume et le panini attend sur l'assiette. On le prend (E, porte
## ouverte) : il va dans la poche du joueur (SnackUse). Rien n'est sauvegardé : un panini oublié se
## recommande. Origine = celle du micro-ondes.

enum State { IDLE, ORDERED, READY }

const DROP := 2.2  # descente du bloc dans le tuyau (s)

var state := State.IDLE
var oven: Microwave
var w: MineFloor
var _panini: Node3D


func setup(world: MineFloor, microwave: Microwave) -> void:
	w = world
	oven = microwave
	_panini = Snack.model(world)
	_panini.visible = false
	_panini.position = Vector3(Microwave.CAVITY_X, 0.105, Microwave.PLATE_Z)
	_panini.rotation.y = 0.12
	add_child(_panini)


## Pourquoi on ne peut pas commander (ou manger) maintenant, ou "".
func refusal() -> String:
	if not Needs.unlocked("food"):
		return "-"
	var why := w.needs.locked()
	if why != "":
		return why
	return ""


func order() -> void:
	if state != State.IDLE or oven.is_open or refusal() != "" or w.needs.busy():
		w.sfx.ui("error")
		return
	state = State.ORDERED
	var block := MeshInstance3D.new()  # le bloc de la livraison, dans le tuyau
	block.mesh = Shapes.box(Vector3(0.1, 0.1, 0.1))
	block.material_override = w.material(Color(0.55, 0.55, 0.58))
	var top := MineFloor.HEIGHT - oven.position.y
	block.position = Vector3(Microwave.CAVITY_X, top, Microwave.PLATE_Z)
	add_child(block)
	var t := create_tween()
	t.tween_property(block, "position:y", Microwave.SIZE.y + 0.1, DROP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func():
		block.queue_free()
		_arrive())


func _arrive() -> void:
	state = State.READY
	_panini.visible = true
	oven.glow(true)
	w.sfx.at("bell", oven.global_position, -8.0)


## Prend le panini (porte ouverte) : il passe dans la poche du joueur (SnackUse), où l'on peut le manger ou le jeter.
func take() -> void:
	if state != State.READY or not oven.is_open or refusal() != "" or not w.player.snacker.take():
		return
	state = State.IDLE
	_panini.visible = false
	oven.glow(false)
	w.sfx.at("pick", oven.global_position, -6.0, 0.1)
