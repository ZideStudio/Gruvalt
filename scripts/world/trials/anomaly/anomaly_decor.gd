class_name AnomalyDecor
extends RefCounted
## Suite du catalogue de « Trouvez l'anomalie » (Anomalies) : meubles renversés ou retournés, bloc qui flotte, Roombot
## de trop, fenêtre murée ou propre, bandeau du plafond rouge, pan de mur d'une autre teinte, faux numéro d'étage,
## EXIT éteint, porte palière entrouverte, micro-ondes à la porte changée, collecteur plus petit, caméra en double.
## Chaque anomalie garde de quoi tout remettre (Anomalies.undo, _keep) et renvoie ses zones, vides si elle n'a pas
## lieu d'être ici.

const RED := Color(0.95, 0.06, 0.04)
const CONCRETE := Color(0.32, 0.31, 0.3)  # teinte des murs (RoomBuilder)


static func apply(a: Anomalies, id: String) -> Array[AABB]:
	var w := a.w
	match id:
		"float_block":
			var block := Blocks.model(w, Economy.roll_material(w.blocks.spec, w.rng), [0, 1, 2, 3, 4, 5])
			block.position = Vector3(a.share.rng.randf_range(-0.6, 0.6), 3.2, a.share.rng.randf_range(-0.6, 0.6))
			block.rotation = Vector3(0.15, a.share.rng.randf() * TAU, 0.1)
			a.host.add_child(block)
			a.undo(block.queue_free)
			return [Anomalies.box(w.level, block)]
		"bed_up":  # sur le flanc, matelas vers la salle
			return _tip(a, a._node("Bed"), Vector3(0, 0, PI / 2))
		"toilet_side":
			return _tip(a, a._node("Toilet"), Vector3(PI / 2, 0, 0))
		"slot_back":
			return _tip(a, a._node("SlotMachine"), Vector3(0, PI, 0))
		"window_wall", "window_clear":
			return _window(a, id == "window_wall")
		"strip_red":
			var strips := w.level.get_children().filter(func(n): return n is MeshInstance3D and w.rig.has("strip") \
				and n.material_override == w.rig.strip)
			if strips.is_empty():
				return []
			var strip: MeshInstance3D = a.share.any(strips)
			var old := strip.material_override
			strip.material_override = w.material(RED, true)
			a.undo(func():
				if is_instance_valid(strip):
					strip.material_override = old)
			return [Anomalies.box(w.level, strip)]
		"roombot_bed":
			var bed := a._node("Bed")
			if bed == null:
				return []
			var bot := RoombotModel.new()
			a.host.add_child(bot)
			bot.setup(w, w.material(Color(0.5, 0.5, 0.52)))
			bot.global_position = bed.to_global(Vector3(0.1, 0.92, -0.6))
			bot.rotation.y = a.share.rng.randf() * TAU
			a.undo(bot.queue_free)
			return [Anomalies.box(w.level, bed), Anomalies.box(w.level, bot)]
		"floor_number":
			var paint := a._node("FloorNumber") as MeshInstance3D
			if paint == null:
				return []
			var fake := paint.duplicate() as MeshInstance3D
			fake.mesh = FloorNumber._mesh(str(w.level_floor - 1))
			w.level.add_child(fake)
			paint.visible = false
			a.undo(func():
				fake.queue_free()
				if is_instance_valid(paint):
					paint.visible = true)
			return [Anomalies.box(w.level, fake)]
		"exit_off":
			var sign := a._node("ExitSign")
			var glow := a._node("ExitGlow")
			if sign == null:
				return []
			var zones := a._recolor(sign, w.material(Color(0.08, 0.12, 0.09)))
			for label: Label3D in sign.find_children("*", "Label3D", true, false):
				var tint := label.modulate
				label.modulate = Color(0.25, 0.27, 0.25)
				a.undo(func():
					if is_instance_valid(label):
						label.modulate = tint)
			if glow:
				glow.visible = false
				a.undo(func():
					if is_instance_valid(glow):
						glow.visible = true)
			return zones
		"door_ajar":  # un battant tiré d'une main
			if w.outer_doors.is_empty():
				return []
			var door: Node3D = a.share.any(w.outer_doors)
			a._keep(door)
			door.position.x += signf(door.position.x) * 0.3
			var zones: Array[AABB] = []
			for d: Node3D in w.outer_doors:
				zones.append(Anomalies.box(w.level, d))
			return zones
		"oven_open":  # ouverte si elle était fermée, fermée si elle était ouverte
			var oven := a._node("Microwave") as Microwave
			if oven == null:
				return []
			a._keep(oven.door)
			oven.door.rotation.y = 0.0 if oven.is_open else -1.4
			return [Anomalies.box(w.level, oven)]
		"small_collector":
			if not is_instance_valid(w.collector):
				return []
			var before := Anomalies.box(w.level, w.collector)
			a._keep(w.collector)
			w.collector.scale *= 0.85
			return [before]
		"double_cam":
			var cams := w.cams.room_cams().filter(func(c): return c.position.x > MineFloor.ROOM_HALF - 1.0)  # celle de la borne
			if cams.is_empty():
				return []
			var cam: SecurityCam = cams[0]
			var twin := SecurityCams.make(w, a.host, cam.position + Vector3(0, 0.05, 0.8), cam.rotation + Vector3(0, -0.08, 0), 1.0)
			a.undo(twin.queue_free)
			return [Anomalies.box(w.level, cam), Anomalies.box(w.level, twin)]
		"grey_wall":
			return _grey_wall(a)
	return []


## Meuble tourné de turn (rotation ajoutée), puis reposé au sol et gardé dans la salle.
static func _tip(a: Anomalies, n: Node3D, turn: Vector3) -> Array[AABB]:
	if n == null:
		return []
	a._keep(n)
	n.rotation += turn
	var r := MineFloor.ROOM_HALF - 0.05
	var b := Anomalies.box(a.w.level, n).grow(-Anomalies.GROW)
	var shift := Vector3(0, 0.005 - b.position.y, 0)
	shift.x = maxf(-r - b.position.x, 0.0) - maxf(b.end.x - r, 0.0)
	shift.z = maxf(-r - b.position.z, 0.0) - maxf(b.end.z - r, 0.0)
	n.position += shift
	return [Anomalies.box(a.w.level, n)]


## Une fenêtre de la salle au hasard : murée (un pan de béton côté salle), ou propre (on voit net à travers).
static func _window(a: Anomalies, wall: bool) -> Array[AABB]:
	var w := a.w
	var panes := w.level.get_children().filter(func(n): return n is StaticBody3D and n.has_meta("window"))
	if panes.is_empty():
		return []
	var glass: StaticBody3D = a.share.any(panes)
	if wall:
		var width: float = glass.get_meta("window")
		var inward := Vector3(-signf(glass.position.x), 0, 0)
		var kind := "boss_wall" if Economy.is_boss(w.level_floor) else "wall"  # le béton de la salle
		var patch := w.box(a.host, Vector3(0.12, 1.3, width + 0.3), glass.position + inward * 0.08, w.surface(kind, CONCRETE))
		a.undo(patch.queue_free)
		return [Anomalies.box(w.level, patch)]
	var clean := w.material(Color(0.75, 0.85, 0.9)).duplicate() as StandardMaterial3D
	clean.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clean.albedo_color.a = 0.08
	return a._recolor(glass, clean)


## Pan de mur d'une autre teinte (le noir des boss dans une salle normale, et inversement), au-dessus des fenêtres
## d'un mur latéral, loin des caméras.
static func _grey_wall(a: Anomalies) -> Array[AABB]:
	var w := a.w
	var r := MineFloor.ROOM_HALF
	var kind := "wall" if Economy.is_boss(w.level_floor) else "boss_wall"
	var side := 1.0 if a.share.rng.randf() < 0.5 else -1.0
	var half := 1.0 if a.share.rng.randf() < 0.5 else -1.0
	var length := r - 5.0
	var size := Vector3(0.04, MineFloor.HEIGHT - 3.0, length)
	var at := Vector3(side * (r - 0.03), 3.0 + size.y / 2.0, half * (2.5 + length / 2.0))
	var patch := w.box(a.host, size, at, w.surface(kind, CONCRETE))
	a.undo(patch.queue_free)
	return [Anomalies.box(w.level, patch)]
