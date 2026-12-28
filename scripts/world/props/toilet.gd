class_name Toilet
extends StaticBody3D
## Toilettes de cellule en inox : cuvette creuse avec de l'eau au fond, réservoir contre le mur, et une lunette
## (son propre corps, ToiletLid) qui se relève et se rabat en la visant, E maintenu, et en levant ou baissant la caméra
## (ou en la tournant à droite ou à gauche) ; E sur la cuvette, lunette relevée jusqu'en haut, pour s'asseoir. Origine = au sol contre le mur, cuvette vers +z local ; les colliers
## laissent sauter sur la cuvette.

const SCALE := 2.0
const OPEN_ANGLE := -1.45
const CLOSE_AT := 0.4  # lâchée à moins de ça (rad) de la fermeture, la lunette claque
const YAW_HALF := 1.1  # assis, la vue tourne de ± ça autour de la salle (rad)
const DRAG := 1.6  # rad de lunette par rad de vue levée (ou tournée à droite)
const TOP := 0.06  # à moins de ça (rad) du haut, elle compte relevée
const SNAP := 0.25  # lâchée à moins de ça (rad) du haut, elle s'y cale

var vis := Node3D.new()  # tout le visuel, à l'échelle SCALE
var lid := Node3D.new()  # charnière à l'arrière de la cuvette
var is_open := false  # relevée jusqu'en haut : on peut s'asseoir
var world: MineFloor
var _cols: Array[CollisionShape3D] = []  # coupées le temps qu'on y est assis
var _dragging := false
var _pitch := 0.0
var _yaw := 0.0
var _angle := 0.0
var _tween: Tween
var _rng := RandomNumberGenerator.new()


func setup(w: MineFloor) -> void:
	world = w
	_rng.randomize()
	vis.scale = Vector3.ONE * SCALE
	add_child(vis)
	var steel := w.surface("steel", Color(0.6, 0.62, 0.65))
	_part(Vector3(0.3, 0.3, 0.36), Vector3(0, 0.15, 0.32), steel)  # pied
	# Cuvette : quatre bords autour d'un creux, eau au fond.
	_part(Vector3(0.42, 0.12, 0.05), Vector3(0, 0.36, 0.545), steel)
	_part(Vector3(0.42, 0.12, 0.05), Vector3(0, 0.36, 0.145), steel)
	for s in [-1, 1]:
		_part(Vector3(0.05, 0.12, 0.36), Vector3(s * 0.185, 0.36, 0.345), steel)
	_part(Vector3(0.36, 0.03, 0.4), Vector3(0, 0.315, 0.345), steel)  # fond, sous l'eau : elle n'y flotte plus
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.32, 0.46, 0.55, 0.75)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.metallic = 0.3
	water.roughness = 0.05
	var surface := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.3, 0.33)
	surface.mesh = plane
	surface.material_override = water
	surface.position = Vector3(0, 0.335, 0.345)
	vis.add_child(surface)
	_part(Vector3(0.42, 0.42, 0.14), Vector3(0, 0.63, 0.07), steel)  # réservoir
	# Lunette relevable.
	lid.position = Vector3(0, 0.43, 0.15)
	vis.add_child(lid)
	var board := MeshInstance3D.new()
	board.mesh = Shapes.box(Vector3(0.42, 0.025, 0.42))
	board.material_override = w.surface("fabric", Color(0.86, 0.85, 0.82))
	board.position = Vector3(0, 0.0125, 0.21)
	lid.add_child(board)
	var body := ToiletLid.new()
	body.seat = self
	lid.add_child(body)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.42, 0.05, 0.42)  # un peu plus épaisse que la planche : facile à viser
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, 0.0125, 0.21)
	body.add_child(col)
	_cols.append(col)
	# Colliders bas (cuvette à ~0,75 m) : on saute dessus ; le réservoir seul monte jusqu'en haut.
	_collider(Vector3(0.44, 0.38, 0.5), Vector3(0, 0.19, 0.32))
	_collider(Vector3(0.44, 0.84, 0.14), Vector3(0, 0.42, 0.07))


func _collider(size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size * SCALE
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = pos * SCALE
	add_child(c)
	_cols.append(c)


func _solid(on: bool) -> void:
	for c in _cols:
		c.disabled = not on


func _part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position = pos
	vis.add_child(mi)


## Les besoins que la cuvette soulage maintenant (vessie, transit : ceux dont la jauge a commencé).
func _needs() -> Array:
	return ["bladder", "bowel"].filter(func(id): return Needs.unlocked(id) and Needs.level(id) > 0.0)


func _blocked() -> String:
	return world.needs.locked()


## E sur la cuvette, lunette levée et un besoin à soulager : s'y asseoir (une durée au hasard, caméra bridée, chasse
## d'eau à la fin ; la lunette reste levée).
func grab() -> void:
	if not usable():
		return
	GameState.journal.record("prop", "toilet")
	_sit(_needs())


## Rien à relâcher sur la cuvette (le joueur appelle release() de tout ce qu'il a saisi).
func release() -> void:
	pass


## Lunette (ToiletLid), E ou clic maintenus : elle suit la caméra (lever ou tourner à droite l'ouvre, baisser ou tourner
## à gauche la rabat) ; lâchée près de la fermeture, elle retombe, près du haut elle s'y cale ; sinon elle reste où on la
## laisse. Jamais d'un simple appui.
func lid_grab() -> void:
	if not lid_usable():
		return
	GameState.journal.record("prop", "toilet")
	if _tween:
		_tween.kill()
	_dragging = true
	_pitch = world.player.cam.rotation.x
	_yaw = world.player.rotation.y
	_angle = lid.rotation.x


func lid_release() -> void:
	if not _dragging:
		return
	_dragging = false
	if lid.rotation.x > -CLOSE_AT:
		_lid(false)
	elif lid.rotation.x < OPEN_ANGLE + SNAP:
		_lid(true)


func _process(_delta: float) -> void:
	if _dragging:
		var p := world.player
		var lift := p.cam.rotation.x - _pitch + angle_difference(p.rotation.y, _yaw)  # vers le haut ou la droite : positif
		lid.rotation.x = clampf(_angle - lift * DRAG, OPEN_ANGLE, 0.0)
		is_open = lid.rotation.x < OPEN_ANGLE + TOP


## Lunette rabattue à plat (NeedsTutorial : fin de la leçon).
func closed() -> bool:
	return not _dragging and lid.rotation.x > -0.02


func _lid(open: bool) -> void:
	var was := is_open or lid.rotation.x < -0.05
	is_open = open
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(lid, "rotation:x", OPEN_ANGLE if open else 0.0, 0.35).set_trans(Tween.TRANS_QUAD)
	if was and not open:
		world.sfx.at("land", global_position + Vector3(0, 0.9, 0.3), -12.0, 0.3)


## Point de la cuvette (local au poste, sol) : où le joueur s'assoit, ou juste devant pour y venir et en repartir.
func _spot(z: float) -> Vector3:
	return to_global(Vector3(0, 0, z))


func _sit(ids: Array) -> void:
	var p := world.player
	_solid(false)
	var time := Needs.sit_time(_rng, ids)
	var face := global_rotation.y + PI  # assis sur la cuvette, dos au réservoir : il regarde la salle, sans pouvoir se retourner
	var from := p.rotation.y
	create_tween().tween_method(func(k: float): p.rotation.y = lerp_angle(from, face, k), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	p.motion.push([_spot(0.34 * SCALE)], func():
		world.needs.start(time, 0.9, -0.3, func():
			for id in ids:
				world.needs.relieve(id, float(Economy.data.needs[id].relief))
			world.needs.done.emit("toilet")
			world.sfx.at("synth_flush", global_position, 0.0)
			p.motion.push([_spot(0.9 * SCALE)], func(): _solid(true)))
		if is_instance_valid(world.needs.use):
			world.needs.use.limit_yaw(face, YAW_HALF))


func lid_usable() -> bool:
	return _blocked() == "" and not world.needs.busy()


func lid_hint() -> String:
	var why := _blocked()
	if why != "":
		return why
	return tr("CLOSE_LID_DRAG") if is_open else tr("LIFT_LID_DRAG")


func usable() -> bool:
	return is_open and lid_usable() and not _needs().is_empty()


func hint() -> String:
	var why := _blocked()
	if why != "":
		return why
	return tr("SIT_DOWN") if is_open and not _needs().is_empty() else ""
