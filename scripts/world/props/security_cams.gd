class_name SecurityCams
extends Node
## Caméras de surveillance (SecurityCam) : une sur le mur du collecteur, une au-dessus de la borne du terminal, une
## plus petite dans la cabine. Une seule allumée à la fois : celle de la cabine si le joueur y est, sinon la plus
## proche de lui. Celles d'une salle voisine restent en décor, éteintes.

const ROOM_Y := 3.6  # hauteur des caméras de la salle

var _w: MineFloor
var _cabin: SecurityCam
var _room := []  # caméras de l'étage courant (et de celui qu'on quitte, figé, pendant une montée)
var stare := false  # toutes celles de la salle fixent le joueur (FreezeEvent : le boss regarde)


## Caméra de la cabine, au coin du plafond à gauche du fond, tournée vers la porte.
func setup(w: MineFloor) -> void:
	_w = w
	var h := Elevator.HALF
	var inner := ElevatorCabin.WALL + ElevatorCabin.PANEL + 0.08
	var k := 0.5
	_cabin = make(w, w.elevator.cabin, Vector3(-h.x + inner, h.y - 0.1, -h.z + inner), Vector3(-0.04, -PI * 0.75, 0.03), k, 0.08 * sqrt(2.0) / k)
	_cabin.reach = 1.1


## Caméras d'une salle : à côté de la cheminée du collecteur, et au-dessus de la borne du terminal.
static func room(w: MineFloor, r: float) -> void:
	var a := make(w, w.level, Vector3(-r + 0.02, ROOM_Y, 1.0), Vector3(-0.05, -PI / 2 + 0.04, 0.03), 1.0)
	var b := make(w, w.level, Vector3(r - 0.02, ROOM_Y - 0.05, 0.05), Vector3(-0.03, PI / 2 - 0.03, -0.04), 1.0)
	if w.rival.is_empty():
		w.cams._room.append_array([a, b])


## Caméras de la salle (AnomalyEvent en bloque une).
func room_cams() -> Array:
	return _room.filter(func(c): return is_instance_valid(c) and c.can_process())


## back > 0 : sans platine, bras enfoncé de back (dans le repère de la caméra) jusqu'au coin.
static func make(w: MineFloor, parent: Node3D, pos: Vector3, rot: Vector3, k: float, back := 0.0) -> SecurityCam:
	var c := SecurityCam.new()
	c.position = pos
	c.rotation = rot
	c.scale = Vector3.ONE * k
	parent.add_child(c)
	c.setup(w, back <= 0.0, back)
	return c


func _process(delta: float) -> void:
	_room = _room.filter(func(c): return is_instance_valid(c))
	var eye := _w.player.cam.global_position
	var best: SecurityCam = _cabin if _w.elevator._player_inside() else null
	if best == null:
		var near := INF
		for c: SecurityCam in _room:
			var d := c.global_position.distance_squared_to(eye)
			if d < near and c.can_process():  # l'étage quitté, figé, n'en a plus
				near = d
				best = c
	for c: SecurityCam in _room + [_cabin]:
		if c.jammed:
			continue
		if c == best or (stare and c != _cabin):
			c.follow(eye, delta)
		else:
			c.rest(delta)
