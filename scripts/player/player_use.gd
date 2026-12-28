class_name PlayerUse
extends RefCounted
## Ce qui se sert au réticule (bouton, poste, écran, levier) : l'action principale et E y font la même chose. L'aide
## n'affiche que la touche première de l'objet (PlayerHints) : E pour les boutons et les postes, le clic pour les écrans.


## Bouton, poste, écran ou levier.
static func usable(c: Object) -> bool:
	return is_instance_valid(c) and (c.has_meta("press") or c.has_method("click") or c.has_method("interact")
		or c.has_method("grab")) and locked(c).is_empty()


## Bouton verrouillé (métadonnée « locked » : Callable qui rend pourquoi, "" s'il ne l'est pas) : ni E, ni clic ;
## l'aide montre la raison, sans touche.
static func locked(c: Object) -> String:
	return str(c.get_meta("locked").call()) if c.has_meta("locked") else ""


## Se sert de c ; un levier reste tenu jusqu'au relâchement de la touche (key) qui l'a saisi. Faux : rien à utiliser.
static func activate(p: Player, c: Object, key: String) -> bool:
	if not usable(c):
		return false
	if c.has_method("grab"):
		if not is_instance_valid(p.grabbed):
			p.grabbed = c
			p.grab_key = key
			c.grab()
	elif c.has_method("click"):
		c.click()
	elif c.has_method("interact"):
		c.interact()
	else:
		press(p, c)
	return true


## Écran cliquable de plus loin que la main (grand écran) que vise le réticule.
static func far_screen(p: Player) -> Object:
	for screen in p.get_tree().get_nodes_in_group("far_screens"):
		if screen.hovering():
			return screen
	return null


## Enfonce un bouton : le sien (on_press) ou celui de l'ascenseur.
static func press(p: Player, c: Node3D) -> void:
	push(c)
	if c.has_meta("on_press"):
		c.get_meta("on_press").call()
	else:
		p.world.elevator.press(c.get_meta("press"))


## Effet poussoir : le bouton s'enfonce le long de sa normale "out" puis revient.
static func push(body: Node3D) -> void:
	if not body.has_meta("rest"):
		body.set_meta("rest", body.position)
	var rest: Vector3 = body.get_meta("rest")
	body.position = rest - body.get_meta("out", Vector3.ZERO) * 0.02
	body.create_tween().tween_property(body, "position", rest, 0.15)
