class_name MicrowaveFood
extends Node3D
## Commande du micro-ondes (Microwave) : le bouton orange (gris jusqu'au panini pris) envoie une livraison : WAIT s
## d'attente, puis elle descend en bosse dans le tuyau (MicrowavePipe) en SLIDE s, porte verrouillée fermée ; prête, la
## lumière s'allume et le panini attend sur l'assiette. On le prend (E, porte
## ouverte) : il va dans la poche du joueur (SnackUse). Rien n'est sauvegardé : un panini oublié se
## recommande. Origine = celle du micro-ondes.

enum State { IDLE, ORDERED, READY }

const WAIT := 2.0  # avant que la livraison parte (s)
const SLIDE := 1.0  # sa descente dans le tuyau (s)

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
	oven.button_lit(false)
	var t := create_tween()  # lié au nœud : un étage reconstruit l'emporte
	t.tween_interval(WAIT)
	t.tween_callback(func(): oven.pipe.drop(SLIDE, _arrive))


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
	oven.button_lit(true)
	w.sfx.at("pick", oven.global_position, -6.0, 0.1)
