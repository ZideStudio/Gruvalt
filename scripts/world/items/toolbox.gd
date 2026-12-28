class_name Toolbox
extends StaticBody3D
## Caisse à outils, cœur du boss du -1 dès la phase 2 (laissée par son tourbillon, BossVortex) : au centre de la salle,
## là où était le bloc, posée sur lui en miniature (ToolboxStand). Couvercle (ToolboxLid, son propre corps) sur une
## charnière au dos : E ou clic maintenus, il suit la vue comme la porte du micro-ondes (vers le haut ou à gauche :
## ouvre) ; lâché près de la fermeture, il se referme, sinon il reste où on le laisse. Dedans, un simple tournevis à
## prendre (inventaire, comme le panini). État dans GameState.toolbox : "closed", "open", "taken" ; il y retourne à
## chaque réveil après une mort dehors (DeathFall). Elle reste là, vide, tant que dure la phase. En
## phase 3, toujours vide : le tableau électrique est déjà ouvert. Calque 1 : E la voit.

const SIZE := Vector3(0.56, 0.24, 0.28)
const FLOOR := 0.1  # fond plein du bac (m)
const RIM := 0.2  # haut des parois : le couvercle s'y pose
const WALL := 0.02
const RED := Color(0.72, 0.12, 0.08)
const OPEN := -1.9  # couvercle grand ouvert (rad)
const CLOSE_AT := 0.35  # lâché à moins de ça de la fermeture, il se referme
const DRAG := 1.8  # rad de couvercle par rad de vue balayée
const LEAVE := 2.5  # parti plus loin, il le lâche (m)

var w: MineFloor
var dragging := false
var _lid := ToolboxLid.new()
var _driver: StaticBody3D
var _parts: Array[MeshInstance3D] = []
var _hovered := false
var _yaw := 0.0
var _pitch := 0.0
var _angle := 0.0
var _tween: Tween


## Sur l'étage du boss du -1 battu, dès la phase 2, tant qu'elle existe ; null sinon. Au centre de la salle, droite,
## charnière du côté opposé à l'ascenseur : le couvercle s'ouvre vers le fond, on voit dedans en arrivant.
static func place(world: MineFloor, f: int) -> Toolbox:
	if GameState.phase < 2 or GameState.toolbox.is_empty() or not Economy.is_boss(f) or not Economy.is_last_floor(f):
		return null
	var stand := ToolboxStand.build(world, f)
	world.level.add_child(stand)
	var t := Toolbox.new()
	t.position.y = ToolboxStand.SIDE + 0.004
	t.rotation.y = PI
	stand.add_child(t)
	t.build(world)
	return t


func build(world: MineFloor) -> void:
	w = world
	collision_layer = 1
	collision_mask = 0
	var red := w.surface("steel", RED)
	var dark := w.material(Color(0.12, 0.1, 0.1))
	var high := RIM - FLOOR
	_solid(Vector3(SIZE.x, FLOOR, SIZE.z), Vector3(0, FLOOR / 2, 0), red)
	for s in [-1, 1]:  # parois : un bac ouvert sous le couvercle
		_solid(Vector3(SIZE.x, high, WALL), Vector3(0, FLOOR + high / 2, s * (SIZE.z - WALL) / 2), red)
		_solid(Vector3(WALL, high, SIZE.z - 2 * WALL), Vector3(s * (SIZE.x - WALL) / 2, FLOOR + high / 2, 0), red)
	_part(self, Vector3(SIZE.x - 2 * WALL, 0.004, SIZE.z - 2 * WALL), Vector3(0, FLOOR + 0.002, 0), dark)  # fond du bac
	for x in [-1, 1]:  # loquets
		_parts.append(_part(self, Vector3(0.04, 0.05, 0.012), Vector3(x * SIZE.x * 0.3, RIM - 0.015, SIZE.z / 2 + 0.004),
			w.material(Color(0.75, 0.75, 0.78))))
	_build_lid(red, dark)
	if GameState.toolbox != "taken" and GameState.phase == 2:
		_screwdriver()
	if GameState.toolbox != "closed":
		_lid.rotation.x = OPEN


func _build_lid(red: Material, dark: Material) -> void:
	var h := SIZE.y - RIM
	_lid.box = self
	_lid.collision_layer = 1
	_lid.collision_mask = 0
	_lid.position = Vector3(0, RIM, -SIZE.z / 2)  # charnière au dos
	add_child(_lid)
	_parts.append(_part(_lid, Vector3(SIZE.x, h, SIZE.z), Vector3(0, h / 2, SIZE.z / 2), red))
	_parts.append(_part(_lid, Vector3(SIZE.x * 0.5, 0.025, 0.03), Vector3(0, h + 0.035, SIZE.z / 2), dark))  # poignée
	for x in [-1, 1]:
		_parts.append(_part(_lid, Vector3(0.025, 0.04, 0.025), Vector3(x * SIZE.x * 0.25, h + 0.015, SIZE.z / 2), dark))
	var col := CollisionShape3D.new()
	col.shape = _box(Vector3(SIZE.x, h, SIZE.z))
	col.position = Vector3(0, h / 2, SIZE.z / 2)
	_lid.add_child(col)


## Le tournevis à prendre, couché en travers au fond du bac, sous le couvercle : son propre corps (E le vise
## seul, couvercle ouvert).
func _screwdriver() -> void:
	_driver = StaticBody3D.new()
	_driver.collision_layer = 1
	_driver.collision_mask = 0
	_driver.position = Vector3(0.0, FLOOR + 0.02, 0.0)
	_driver.rotation = Vector3(0, 0.25, PI / 2)
	add_child(_driver)
	_part(_driver, Vector3(0.032, 0.11, 0.032), Vector3(0, -0.04, 0), w.material(Color(0.85, 0.15, 0.1)))
	_part(_driver, Vector3(0.034, 0.012, 0.034), Vector3(0, -0.02, 0), w.material(Color(0.95, 0.8, 0.15)))
	_part(_driver, Vector3(0.009, 0.12, 0.009), Vector3(0, 0.07, 0), w.surface("steel", Color(0.75, 0.77, 0.8)))
	_part(_driver, Vector3(0.016, 0.012, 0.004), Vector3(0, 0.135, 0), w.surface("steel", Color(0.75, 0.77, 0.8)))
	var col := CollisionShape3D.new()
	col.shape = _box(Vector3(0.05, 0.24, 0.05))
	col.position.y = 0.02
	_driver.add_child(col)
	_driver.set_meta("hint", "TAKE_SCREWDRIVER")
	_driver.set_meta("press", "toolbox")
	_driver.set_meta("on_press", _take)


func is_open() -> bool:
	return _lid.rotation.x < -CLOSE_AT


func usable() -> bool:
	return true


func hint() -> String:
	return tr("CLOSE_DRAG") if is_open() else tr("OPEN_DRAG")


## Le couvercle suit la vue jusqu'au relâchement.
func grab() -> void:
	if _tween:
		_tween.kill()
	var p := w.player
	_yaw = p.rotation.y
	_pitch = p.cam.rotation.x
	_angle = _lid.rotation.x
	dragging = true


func release() -> void:
	if not dragging:
		return
	dragging = false
	if not is_open():
		_close()
	elif GameState.toolbox == "closed":
		GameState.toolbox = "open"
		GameState.save_game()


func _close() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_lid, "rotation:x", 0.0, 0.15).set_trans(Tween.TRANS_QUAD)
	_tween.tween_callback(func(): w.sfx.at("land", global_position, -14.0, 0.3))
	if GameState.toolbox == "open":
		GameState.toolbox = "closed"
		GameState.save_game()


func _take() -> void:
	if not is_open() or not is_instance_valid(_driver):
		return
	GameState.toolbox = "taken"
	_driver.queue_free()
	GameState.carry("screwdriver", true)
	w.player.equip(Player.Tool.SCREWDRIVER)
	w.sfx.at("clink", global_position, -4.0)
	GameState.save_game()


func _process(_delta: float) -> void:
	var p := w.player
	var hovered := dragging or p.target == self or p.target == _lid
	if hovered != _hovered:
		_hovered = hovered
		for mi in _parts:
			mi.material_overlay = CelShading.hover() if hovered else null
	if not dragging:
		return
	var was := is_open()
	var turn := angle_difference(p.rotation.y, _yaw) - (p.cam.rotation.x - _pitch)  # à droite ou en bas : ferme
	_lid.rotation.x = clampf(_angle + turn * DRAG, OPEN, 0.0)
	if is_open() and not was:
		w.sfx.at("flap_open", global_position, -6.0, 0.1)
	if p.global_position.distance_to(global_position) > LEAVE:
		release()


## Pavé de la caisse, avec sa collision (fond et parois : on voit le tournevis par-dessus, couvercle ouvert).
func _solid(size: Vector3, pos: Vector3, mat: Material) -> void:
	_parts.append(_part(self, size, pos, mat))
	var col := CollisionShape3D.new()
	col.shape = _box(size)
	col.position = pos
	add_child(col)


static func _box(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


## Pavé sans collision : la caisse, son couvercle et le tournevis ont chacun la leur (E les vise eux, pas leurs morceaux).
static func _part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
