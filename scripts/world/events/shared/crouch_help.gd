class_name CrouchHelp
extends RefCounted
## Carte « s'accroupir » (InfoTips) d'une épreuve qui en a besoin (lasers, Roombot volant) : montrée quand le joueur
## devrait s'accroupir et ne le fait pas, elle reste jusqu'à ce qu'il le fasse (Player.moved) ; retirée à la fin.

var w: MineFloor
var card := {}
var done := false


func _init(world: MineFloor) -> void:
	w = world
	w.player.moved.connect(_on_moved)


func show() -> void:
	if done or not card.is_empty():
		return
	card = InfoTips.card(w, "crouch")
	card.time = 0.0  # jusqu'à ce qu'il s'accroupisse
	card.skip = false
	w.hud.info.push(card)


func _on_moved(what: String) -> void:
	if what == "crouch" and not card.is_empty() and not done:
		done = true
		w.hud.info.complete(card)


func clear() -> void:
	if w.player.moved.is_connected(_on_moved):
		w.player.moved.disconnect(_on_moved)
	if not card.is_empty() and not done:
		w.hud.info.drop(card)
