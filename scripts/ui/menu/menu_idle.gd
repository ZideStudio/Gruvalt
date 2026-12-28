class_name MenuIdle
extends Node
## Menu Échap (PauseMenu) laissé ouvert sans qu'on y touche : la partie, dessinée derrière lui, coûte autant qu'en jeu. Au
## bout de AFTER s sans geste, l'image passe au ralenti et la machine refroidit ; le moindre geste lui rend sa cadence.

const AFTER := 8.0

var menu: PauseMenu
var _idle := 0.0


func _process(delta: float) -> void:
	_idle = _idle + delta if menu.is_open else 0.0
	Settings.rest(_idle > AFTER)


func _input(_e: InputEvent) -> void:
	_idle = 0.0
	Settings.rest(false)
