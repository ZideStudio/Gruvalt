class_name CrashShaft
extends Node3D
## Gaine que la cabine traverse en tombant (ElevatorCrash), vue par la vitre : à chaque étage un mur nu, puis l'étage
## de maintenance tel qu'il est vraiment (ControlRoom), à toutes les phases. Les vitres, qui le montrent noir aux
## trajets des phases 1 et 2 (Maintenance), ne mentent pas pendant la chute. Mêmes hauteurs (Shaft) et même ouverture
## (ControlRoom.BAY) qu'aux trajets : rien d'autre sur le mur, ni porte ni lampe. Une salle bâtie par image, de haut en
## bas : la chute commence lentement. Sans collision.

var w: MineFloor
var _todo: Array[int] = []  # salles encore à bâtir, la plus haute en dernier
var _faked: Array[Node3D] = []  # étage de maintenance noir de l'étage d'arrivée, caché jusqu'au choc


static func make(world: MineFloor) -> CrashShaft:
	var s := CrashShaft.new()
	s.w = world
	var low := int(Economy.data.floor_min)
	s._todo.assign(range(low + 1, int(Economy.data.last_floor) + 1))
	s._walls()
	if world.level_floor == low and not ControlRoom.on():  # au fond, sous la cabine : bâti avec son étage noir
		s._todo.push_front(low)
		s._unmask()
	s._next()
	return s


func _physics_process(_delta: float) -> void:
	_next()


## Mur de la gaine, d'une seule pièce par étage, du sol au plafond de la salle ; au-dessus, ControlRoom a les siens.
func _walls() -> void:
	var concrete := w.surface("wall", RoomBuilder.CONCRETE)
	var bm := BoxMesh.new()  # arêtes franches : les pans se prolongent
	bm.size = Vector3((Elevator.SHAFT_X + 0.25) * 2, ControlRoom.FLOOR + 0.5, 0.5)
	for f in _todo:
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = concrete
		mi.position = Vector3(0, Shaft.floor_y(f) - 0.5 + bm.size.y / 2, -0.25)
		add_child(mi)


func _next() -> void:
	if _todo.is_empty():
		return
	var f: int = _todo.pop_back()
	var room := Node3D.new()
	room.position = Vector3(0, Shaft.floor_y(f), MineFloor.ROOM_HALF)
	add_child(room)
	ControlRoom.build(w, room, f, true)


## Cache l'étage de maintenance noir de l'étage d'arrivée (pavés, blocs et lampes du calque sombre).
func _unmask() -> void:
	for c in w.level.get_children():
		var v: Node = c.get_child(0) if c is StaticBody3D and c.get_child_count() > 0 else c
		if (v is MeshInstance3D or v is MultiMeshInstance3D) and v.layers == MineFloor.DARK \
				or v is OmniLight3D and v.light_cull_mask == MineFloor.DARK:
			c.visible = false
			_faked.append(c)


func _exit_tree() -> void:
	for c in _faked:
		if is_instance_valid(c):
			c.visible = true
