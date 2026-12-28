class_name BlockDamage
extends RefCounted
## Casse progressive d'un bloc. Le nombre de coups ne change pas : chaque coup fait avancer le bloc vers sa casse
## et on affiche le palier atteint (fissures de plus en plus nombreuses, éclats qui sautent). Un bloc long à
## casser montre tous les paliers ; un bloc vite cassé en saute. Quand il cède, il s'effondre en huit morceaux.

const STAGES := 3  # paliers avant la casse
const CRACKS := [3, 7, 12]  # fissures dessinées à chaque palier (les mêmes, plus d'autres)
const CHIPS := 2  # éclats par palier franchi

static var _crack_mats: Array[StandardMaterial3D] = []


const CRUMBLE := 0.45  # destruction progressive d'une grille ou des blocs d'une épreuve (s)

## Palier atteint après hits coups sur needed : 0 = intact, STAGES = sur le point de céder.
static func stage(hits: int, needed: int) -> int:
	return mini(STAGES, floori(float(hits) * (STAGES + 1) / needed))


## Affiche le palier sur le bloc (son visuel est son premier enfant) et fait sauter des éclats s'il a progressé.
static func show(w: MineFloor, body: Node3D, s: int) -> void:
	var before: int = body.get_meta("stage", 0)
	if s <= before:
		return
	body.set_meta("stage", s)
	var vis: Node3D = body.get_child(0)
	var cracks: MeshInstance3D = vis.get_node_or_null("Cracks")
	if cracks == null:
		cracks = MeshInstance3D.new()
		cracks.name = "Cracks"
		cracks.mesh = w.cube(MineFloor.CELL * 1.004)
		cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vis.add_child(cracks)
	cracks.material_override = _crack_material(s)
	var size := MineFloor.CELL / 2
	for k in (s - before) * CHIPS:
		var from := Vector3(randf_range(-size, size), randf_range(0.0, size), randf_range(-size, size))
		from[randi() % 3] = size * signf(randf() - 0.3)  # sur une face, plutôt en haut et devant
		var out := (from.normalized() + Vector3.UP) * randf_range(1.2, 2.2)
		_fly(w, w.cube([0.08, 0.11, 0.14].pick_random()), body.position + from, out, 0.7, null, body.get_meta("shade", 1.0))


## Blocs détruits l'un après l'autre, au hasard, en moins de within secondes (début et fin d'une épreuve) : chacun
## s'effondre (shatter), sans lâcher de pépites ; leur collision part tout de suite.
static func crumble(w: MineFloor, bodies: Array, within := CRUMBLE) -> void:
	var loud := 0
	for body in bodies:
		if not is_instance_valid(body):
			continue
		if body is CollisionObject3D:
			body.collision_layer = 0
		var tw := (body as Node).create_tween()
		tw.tween_interval(randf() * within)
		tw.tween_callback(_crumbled.bind(w, body, loud < 6))  # quelques bruits suffisent
		loud += 1
	if is_instance_valid(w.blocks):  # leur appui disparu : les pépites posées dessus retombent
		w.blocks.wake_all()


static func _crumbled(w: MineFloor, body: Node3D, loud: bool) -> void:
	shatter(w, body)
	if loud:
		w.sfx.at("break", body.global_position, -9.0, 0.08)
	body.queue_free()


## Effondrement : huit morceaux du bloc partent de leurs coins, roulent au sol et disparaissent.
static func shatter(w: MineFloor, body: Node3D) -> void:
	var q := MineFloor.CELL / 4
	var mat := w.surface("rock", MineFloor.GREY)
	for corner in 8:
		var off := Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1) * q
		var out := off.normalized() * randf_range(1.5, 2.6) + Vector3.UP * randf_range(0.8, 1.6)
		_fly(w, w.cube(MineFloor.CELL / 2 * 0.92), body.position + off, out, 0.9, mat, body.get_meta("shade", 1.0))


## Débris animé sans physique : parabole, rotation, puis il rétrécit ; il s'arrête au sol. Roche de l'éclat du bloc.
static func _fly(w: MineFloor, mesh: Mesh, from: Vector3, vel: Vector3, time: float, mat: Material = null, shade := 1.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat if mat else w.surface("rock", MineFloor.GREY.darkened(0.15))
	mi.set_instance_shader_parameter("tone", shade)
	mi.position = from
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.level.add_child(mi)
	var spin := Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	var low := (mesh as BoxMesh).size.y / 2 if mesh is BoxMesh else 0.05
	var move := func(k: float) -> void:
		var p := from + vel * k + Vector3.DOWN * 4.9 * k * k
		p.y = maxf(p.y, low)
		mi.position = p
		mi.rotation = spin * k
		mi.scale = Vector3.ONE * (1.0 - smoothstep(time * 0.55, time, k))
	var t := mi.create_tween()
	t.tween_method(move, 0.0, time, time)
	t.tween_callback(mi.queue_free)


## Fissures sombres, tracées une fois (marches au hasard qui se ramifient) et plaquées en triplanaire.
static func _crack_material(s: int) -> StandardMaterial3D:
	if _crack_mats.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 23
		var lines := []
		for c in CRACKS[-1]:
			var p := Vector2(rng.randf() * 64, rng.randf() * 64)
			var dir := Vector2.from_angle(rng.randf() * TAU)
			var line := []
			for step in rng.randi_range(14, 34):
				line.append(p)
				dir = dir.rotated(rng.randf_range(-0.6, 0.6))
				p += dir
			lines.append(line)
		for count in CRACKS:
			var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
			for line in lines.slice(0, count):
				for p in line:
					img.set_pixel(posmod(int(p.x), 64), posmod(int(p.y), 64), Color(0.04, 0.035, 0.03, 0.9))
			var m := StandardMaterial3D.new()
			m.albedo_texture = ImageTexture.create_from_image(img)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.uv1_triplanar = true
			_crack_mats.append(m)
	return _crack_mats[s - 1]
