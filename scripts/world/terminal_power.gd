class_name TerminalPower
extends RefCounted
## Marche/arrêt du terminal (Terminal) : bouton et voyant à droite de l'écran, dalle noire de l'écran éteint. Allumé à
## chaque arrivée dans une salle, et quand on s'en sert (vue écran) ; éteint quand on en sort. Sur un étage de boss,
## hors tension : éteint, et le bouton s'enfonce sans rien allumer. Éteint,
## l'écran est caché (son SubViewport ne se rend plus), sa lampe coupée, et plus rien ne s'y met à jour.

var t: Terminal
var on := true
var cut := false  # étage de boss : hors tension, rien ne l'allume
var button: StaticBody3D
var _led := MeshInstance3D.new()
var _dead := MeshInstance3D.new()  # sans collision : les clics vont au terminal


func _init(terminal: Terminal, head: Node3D) -> void:
	t = terminal
	var w := t.world
	_dead.mesh = Shapes.rounded_box(Vector3(Terminal.SCREEN.x, Terminal.SCREEN.y, 0.01))
	_dead.material_override = w.material(Color(0.03, 0.035, 0.04))
	_dead.position = Vector3(0, Terminal.SCREEN_Y, 0.222)
	head.add_child(_dead)
	button = w.box(head, Vector3(0.06, 0.06, 0.04), Vector3(Terminal.SCREEN.x / 2 + 0.038, 0.13, 0.232), w.material(Color(0.75, 0.74, 0.7)))
	button.rotation.z = 0.04
	button.set_meta("press", "power")
	button.set_meta("out", Vector3.BACK)
	if w.rival.is_empty() and Economy.is_boss(w.level_floor):
		on = false  # hors tension : le bouton s'enfonce comme d'habitude, mais rien ne s'allume
		cut = true
		button.set_meta("on_press", func(): pass)
	else:
		button.set_meta("on_press", toggle)
	_led.mesh = Shapes.rounded_box(Vector3(0.022, 0.022, 0.01))
	_led.position = Vector3(Terminal.SCREEN.x / 2 + 0.04, 0.21, 0.226)
	head.add_child(_led)


func toggle() -> void:
	on = not on
	show()


func show() -> void:
	t.screen.visible = on
	_dead.visible = not on
	t.glow.visible = on
	_led.material_override = t.world.material(Color(0.2, 1.0, 0.35) if on else Color(0.9, 0.12, 0.08), true)
	if button.has_meta("press"):
		button.set_meta("hint", "TURN_OFF_TERMINAL" if on else "TURN_ON_TERMINAL")
	t.set_process(on)
	if on:
		t._queue(2)
