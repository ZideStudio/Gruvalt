class_name SpectateLift
extends RefCounted
## Ascenseur de la vue d'un autre joueur (SpectateView), en décor : sa cabine bâtie par les mêmes constructeurs
## (ElevatorCabin), ses portes et celles du palier à leur ouverture chez lui (fermées par défaut), ses écrans (étage au
## linteau, « Vous êtes au », saisie au pavé) ; pendant un trajet, une gaine grise où défilent les portes palières des
## étages de prison (pas les étages de maintenance), selon la hauteur de sa cabine (Wire.LIFT).

const WALL := Color(0.36, 0.35, 0.34)
const DOOR := Color(0.2, 0.19, 0.18)

var cabin: Node3D
var shaft: Node3D
var _lift: Elevator  ## ascenseur nu, hors de l'arbre : il porte la cabine, ses portes et ses écrans
var _landing: Array = []  ## portes palières de la salle reconstruite


## À appeler sous Economy.within (étages et hauteurs de sa phase). half : demi-côté de sa salle.
func build(w: MineFloor, root: Node3D, half: float, landing: Array) -> void:
	_lift = Elevator.new()
	ElevatorCabin.build(_lift, w)
	cabin = _lift.cabin
	cabin.position = Vector3(0, 0, Elevator.CABIN_Z - half)  # comme la vraie : derrière le mur de la gaine
	root.add_child(cabin)
	_lift.screen_price.bake()  # son objectif ne se montre pas : écran noir
	_landing = landing
	shaft = _shaft(w, half)
	shaft.visible = false
	root.add_child(shaft)


## Portes, hauteur de la cabine (la gaine défile autour d'elle), écrans.
func apply(d: Dictionary) -> void:
	for g in _lift.glass:
		g.position.x = lerpf(g.get_meta("closed_x"), g.get_meta("open_x"), d.doors)
	for g in _landing:
		if is_instance_valid(g):
			g.position.x = lerpf(g.get_meta("closed_x"), g.get_meta("open_x"), d.landing)
	shaft.position.y = -d.cabin_y
	_lift.arrow.track(d.cabin_y)
	if d.shown != _lift._shown_floor:
		ElevatorCabin._slide(_lift, d.shown)
	_lift.screen_floor.text = _lift.tr("YOU_ARE_ON") % d.shown
	_lift.screen_entry.text = d.entry


func clear() -> void:
	for n in [cabin, shaft]:
		if is_instance_valid(n):
			n.queue_free()
	if is_instance_valid(_lift):
		_lift.free()


## Gaine grise du premier étage au 0 : mur des étages (côté salle), côtés, fond ; une paire de portes palières à chaque
## étage. Matériaux attachés aux murs (pas au monde) : en défilant, ils montrent le mouvement.
static func _shaft(w: MineFloor, half: float) -> Node3D:
	var s := Node3D.new()
	var lo := Shaft.floor_y(int(Economy.data.floor_min)) - 12.0
	var hi := Shaft.floor_y(int(Economy.data.last_floor) + 1) + 12.0
	var mid := (hi + lo) / 2.0
	var grey := w.surface("wall", WALL, false)
	var front := -half  # face côté salle du mur des étages ; la cabine est derrière
	var back := Elevator.CABIN_Z - half - Elevator.HALF.z - 0.05
	var width := Elevator.SHAFT_X * 2.0 + 0.5
	w.box(s, Vector3(width, hi - lo, 0.3), Vector3(0, mid, front - 0.15), grey, true)
	for side in [-1, 1]:
		w.box(s, Vector3(0.25, hi - lo, front - back), Vector3(side * (Elevator.SHAFT_X + 0.125), mid, (front + back) / 2.0), grey, true)
	w.box(s, Vector3(width, hi - lo, 0.25), Vector3(0, mid, back - 0.125), grey, true)
	var door := w.surface("door", DOOR, false)
	var hw := Elevator.LANDING_W / 2.0
	for f in range(int(Economy.data.floor_min), int(Economy.data.last_floor) + 1):
		for side in [-1, 1]:
			w.box(s, Vector3(hw, Elevator.DOOR_H, 0.12), Vector3(side * hw / 2.0, Shaft.floor_y(f) + Elevator.DOOR_H / 2.0,
				front - 0.36), door)
	return s
