class_name ConsoleMaintenance
extends RefCounted
## Commande de visite de l'étage de maintenance (AdminConsole) : le joueur y est posé, à pied, devant la baie vitrée,
## au-dessus de l'étage demandé ; en phase 3, la salle de monitoring (ControlRoom), qui reste alors allumée et animée.
## Sol et murs portent déjà le joueur (RoomBuilder) ; la baie est fermée d'un mur invisible, le temps de l'étage, pour
## ne pas tomber dans la gaine. Retour : respawn.

const HELP := "maintenance <étage> [phase]"
const GUARD := "BayGuard"
const ENTRY := 2.5  # distance à la baie, à l'arrivée (m)


## Rend le message à afficher ; go : construit l'étage f de la phase p (AdminConsole._floor), s'il faut en changer.
static func run(w: MineFloor, args: PackedStringArray, go: Callable) -> String:
	if args.size() < 2 or not args[1].is_valid_int() or (args.size() > 2 and not args[2].is_valid_int()):
		return HELP
	var f := args[1].to_int()
	var p := args[2].to_int() if args.size() > 2 else GameState.phase
	if f >= 0:
		return "Pas d'étage de maintenance au %d" % f
	if GameState.phase != p or w.level_floor != f or w.elevator.riding or w.elevator.moving:
		go.call(f, p)
		if GameState.phase != p or w.level_floor != f:
			return ""  # étage ou phase refusés : _floor a déjà dit pourquoi
	else:  # déjà là : la salle repart de zéro, pour revoir la machine remplir la pile
		for c in w.level.get_children():
			if c is ControlRoom:
				c.free()
				ControlRoom.build(w, w.level, f)
	_guard(w, f)
	var me := w.player
	me.cine.land(me)
	me.cine.look = Vector2.ZERO
	me.global_position = w.level.to_global(Vector3(0, ControlRoom.FLOOR + 0.1, -MineFloor.ROOM_HALF + ENTRY))
	me.rotation = Vector3(0, PI, 0)
	me.cam.rotation = Vector3.ZERO
	me.velocity = Vector3.ZERO
	return "Étage de maintenance du %d, phase %d (retour : respawn)" % [f, p]


## Mur invisible dans l'épaisseur du mur de la gaine, sur toute la hauteur de la baie.
static func _guard(w: MineFloor, f: int) -> void:
	if w.level.has_node(GUARD):
		return
	var tall := Shaft.roof(f) - ControlRoom.FLOOR
	var shape := BoxShape3D.new()
	shape.size = Vector3(ControlRoom.BAY * 2 + 0.2, tall, 0.4)
	var col := CollisionShape3D.new()
	col.shape = shape
	var body := StaticBody3D.new()
	body.name = GUARD
	body.position = Vector3(0, ControlRoom.FLOOR + tall / 2, -(MineFloor.ROOM_HALF + 0.25))
	body.add_child(col)
	w.level.add_child(body)
