class_name Bed
extends StaticBody3D
## Lit en fer (RoomBuilder.furniture) : une plaque fine posée sur le dessus (oreiller compris), la seule à répondre au
## réticule. E : se coucher (SleepSequence) quand le dodo est permis (Needs.nap_ready) ; en phase 1, il reste muet.

var world: MineFloor


func setup(w: MineFloor, size: Vector3, pos: Vector3) -> void:
	world = w
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, 0.04, size.z)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	add_child(col)
	if GameState.phase < 2:
		collision_layer = 0  # muet : le réticule ne le voit pas


func _refusal() -> String:
	var why := world.needs.locked()
	if why != "":
		return why
	if world.needs.busy():
		return "-"
	if not Needs.nap_ready():
		var min := ceili(float(GameState.needs.get(Needs.WAIT, 0.0)) / 60.0)
		return tr("BED_WAIT") % min
	return ""


func usable() -> bool:
	return _refusal() == ""


func hint() -> String:
	var why := _refusal()
	return tr("SLEEP") if why == "" else (why if why != "-" else "")


func interact() -> void:
	if _refusal() == "":
		SleepSequence.begin(world, self)
