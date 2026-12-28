class_name DoorPull
extends StaticBody3D
## Moitié de l'ouverture des portes vitrées, au 0, grandes ouvertes (SurfaceArrival) : ouvertes, les panneaux sont
## presque tout entiers derrière les montants, alors c'est l'embrasure qui se vise (son panneau du milieu s'éclaire).
## E ou clic maintenus, la vue balayée vers le milieu de la porte les referme toutes deux (SurfaceArrival.pull_to), lâchées, elles restent où
## elles se rouvrent lentement (SurfaceArrival.SPRING). Dures : plusieurs coups de souris, en les tenant (revenir en
## arrière ne les rouvre pas) ou en s'y reprenant. Ni aide ni surbrillance avant une première mort dehors, mais elles
## se tirent déjà. Depuis la cabine ou son seuil (SurfaceArrival.can_pull). Calque 1 pour que E et le survol la voient,
## sans collision avec le joueur (il sort au travers) ; retirée une fois les portes refermées.

const DRAG := 0.28  # part de la course par rad de vue balayée : elles résistent, il faut s'y reprendre
const CREAK := 0.35  # entre deux grincements, à chaque nouveau coup (s)
const LEAVE := 2.5  # plus loin, il lâche (m)

var arrival: SurfaceArrival
var side := 1.0  # côté du panneau (x de la cabine)
var dragging := false
var _panel: Node3D
var _yaw := 0.0
var _rest := 0.0  # temps sans tirer (s) : le coup suivant grince
var _hovered := false


static func make(a: SurfaceArrival, panel: Node3D, s: float) -> DoorPull:
	var d := DoorPull.new()
	d.arrival = a
	d.side = s
	d._panel = panel
	d.collision_layer = 1
	d.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(Elevator.DOOR_W / 2, Elevator.DOOR_H * 0.9, 0.3)
	col.shape = shape
	d.add_child(col)
	d.position = Vector3(s * Elevator.DOOR_W / 4, panel.position.y, panel.position.z)  # fixe : la cabine, pas le panneau
	panel.get_parent().add_child(d)
	a.w.player.add_collision_exception_with(d)
	return d


func _exit_tree() -> void:
	var mi := _panel.get_child(0) as MeshInstance3D
	if mi:
		mi.material_overlay = null


func usable() -> bool:
	return is_instance_valid(arrival) and arrival.can_pull()


func hint() -> String:
	return tr("PULL_DOORS") if usable() and GameState.outside_deaths > 0 else ""


func grab() -> void:
	if not usable():
		return
	dragging = true
	_yaw = arrival.w.player.rotation.y
	_rest = CREAK


func release() -> void:
	dragging = false


func _process(delta: float) -> void:
	if not is_instance_valid(arrival):
		return
	var p := arrival.w.player
	var hovered := usable() and (dragging or (p.target == self and GameState.outside_deaths > 0))
	if hovered != _hovered:
		_hovered = hovered
		var mi := _panel.get_child(0) as MeshInstance3D
		if mi:
			mi.material_overlay = CelShading.hover() if hovered else null
	if not dragging:
		return
	if not usable() or p.cam.global_position.distance_to(global_position) > LEAVE:
		dragging = false
		return
	var step := side * angle_difference(_yaw, p.rotation.y) * DRAG
	_yaw = p.rotation.y
	_rest += delta
	if step >= -0.0005:  # vue ramenée pour un autre coup : rien ne se rouvre
		return
	if _rest >= CREAK:
		arrival.w.sfx.at("doors", global_position, -10.0, 0.2)
		p.shake(0.12)
	_rest = 0.0
	arrival.pull_to(arrival.amount + step)
