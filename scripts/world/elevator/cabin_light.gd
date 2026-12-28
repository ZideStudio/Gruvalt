class_name CabinLight
extends RefCounted
## Lumière de la cabine (Elevator) : plafonnier selon la phase (LAMP), repris par le panneau EXIT des salles. La cabine est à elle : ses parois au calque MineFloor.CABIN, hors de ROOM_LIGHTS (les lampes sont sans
## ombres, elles traverseraient les parois), sa lampe sur ce seul calque. Par la porte, la lumière passe à la mesure
## de son ouverture : une lampe du seuil, côté cabine, à la couleur de la salle, faible et courte (le plafonnier reste
## maître de la cabine, sa couleur ne se perd pas) ; une autre, côté salle, à celle du plafonnier. Calques et masques posés à la construction seulement : changés en cours de partie sur des objets déjà
## éclairés, ils laissent au rendu des liens qu'il ne défait plus (erreurs « unpair », crash à la fermeture du jeu).

const LAMP_ENERGY := 0.8  # plafonnier à pleine puissance
## Plafonnier par phase : [couleur, part de LAMP_ENERGY]. Jaune, rouge dès la chute vers la phase 2, jaune.
## Pleine puissance : c'est le fusible grillé qui la baisse, même part en phases 1 et 2 (Fuses.light).
const LAMP := {1: [Color(1.0, 0.84, 0.45), 1.0], 2: [Color(1.0, 0.1, 0.06), 1.0], 3: [Color(1.0, 0.84, 0.45), 1.0]}
## Lampes du seuil, porte grande ouverte : part de la lumière d'en face. Vers l'intérieur, à peine : la lampe de la
## salle est bien plus forte que le plafonnier, et l'éclairerait tout entière.
const SPILL_IN := 0.15
const SPILL_OUT := 0.8


## [couleur, part de LAMP_ENERGY] du plafonnier dans la phase en cours.
static func tone() -> Array:
	return LAMP.get(GameState.phase, LAMP[1])


## Lampes du seuil, au milieu de la porte, de part et d'autre (à la construction de la cabine).
static func build(e: Elevator) -> void:
	for l: OmniLight3D in [e.spill_in, e.spill_out]:
		l.omni_range = 3.5
		l.omni_attenuation = 1.0
		l.light_energy = 0.0
		l.visible = false  # portes fermées : coupées, elles ne coûtent rien au rendu
		l.light_volumetric_fog_energy = 0.0
		e.cabin.add_child(l)
	e.spill_in.omni_range = 1.8  # le seuil et le plancher juste derrière, pas le fond
	e.spill_in.omni_attenuation = 2.0
	e.spill_in.position = Vector3(0, Elevator.DOOR_H * 0.5, Elevator.HALF.z - 0.15)
	e.spill_in.light_cull_mask = MineFloor.CABIN
	e.spill_out.position = Vector3(0, Elevator.DOOR_H * 0.7, Elevator.HALF.z + 0.8)
	e.spill_out.light_cull_mask = MineFloor.ROOM_LIGHTS


## Parois, décor et portes de la cabine au calque CABIN : à la construction, et pour un décor refait (skin), avant
## que le rendu ne les ait éclairés.
static func seal(e: Elevator) -> void:
	_layers(e.cabin)


static func _layers(n: Node) -> void:
	if n is GeometryInstance3D and n.layers != MineFloor.CABIN and not n.layers & (MineFloor.DARK | Surface.OUTSIDE):
		n.layers = MineFloor.CABIN
	for c in n.get_children():
		_layers(c)


## À chaque image, après le plafonnier : la lumière qui passe par la porte.
static func update(e: Elevator) -> void:
	var k := _door(e)
	if e.spill_in.visible != (k > 0.0):  # visibilité seule : sans risque, contrairement aux masques
		e.spill_in.visible = k > 0.0
		e.spill_out.visible = k > 0.0
	if k <= 0.0:
		return
	var room := _room(e)
	if room:
		e.spill_in.light_color = room.light_color
	e.spill_in.light_energy = k * SPILL_IN * (room.light_energy if room and room.visible else 0.0)
	e.spill_out.light_color = e.lamp.light_color
	e.spill_out.light_energy = k * SPILL_OUT * e.lamp.light_energy


## Ouverture des portes de la cabine (0 fermées, 1 ouvertes), d'après la place de leurs panneaux.
static func _door(e: Elevator) -> float:
	if e.glass.is_empty() or not is_instance_valid(e.glass[0]):
		return 0.0
	var g: Node3D = e.glass[0]
	var a: float = g.get_meta("closed_x")
	return clampf((g.position.x - a) / (float(g.get_meta("open_x")) - a), 0.0, 1.0)


## Éclairage d'ensemble de la salle (la grande lampe, dernière des strip_lights : colorée par un boss, éteinte dans le
## noir).
static func _room(e: Elevator) -> Light3D:
	var lights: Array = e.world.rig.get("strip_lights", []) if is_instance_valid(e.world) else []
	return lights.back() if not lights.is_empty() and is_instance_valid(lights.back()) else null
