class_name Microwave
extends StaticBody3D
## Passe-plat façon micro-ondes, sur une tablette contre le mur. Creux, avec une petite assiette : plus tard,
## le panini descend du plafond par le tuyau qui arrive dans son toit (MicrowavePipe). Le bouton orange commande un
## panini (gris, éteint, tant qu'une commande est en cours) ; E maintenu sur la porte (MicrowaveDoor) la fait suivre la
## caméra pour l'ouvrir ou la refermer, jamais d'un simple appui ; E sur l'intérieur, ouvert, prend le panini prêt. L'afficheur donne l'heure de la machine. Origine = contre le mur, façade
## vers +z local.

const SIZE := Vector3(0.8, 0.44, 0.52)
const WALL := 0.03  # épaisseur des parois
const DOOR := Vector3(0.58, 0.376, 0.03)  # porte : remplit l'ouverture, affleurant la façade
const CAVITY := Vector3(0.58, 0.38, 0.46)  # à gauche ; le panneau de commande occupe la droite
const CAVITY_X := -0.08
const OPEN_ANGLE := -1.7  # porte grande ouverte (rad)
const CLOSE_AT := 0.4  # lâchée à moins de ça (rad) de la fermeture, elle se referme ; sinon elle reste où on la laisse
const LATCH := 0.12  # tirée à moins de ça (rad) de la fermeture, elle s'enclenche d'elle-même
const TAP := 0.05  # porte entrouverte de plus que ça (rad) : comptée ouverte (lampe)
const DRAG := 1.8  # rad de porte par rad de vue balayée
const PLATE_Z := 0.28  # centre de l'assiette et du tuyau, depuis le fond

var door := Node3D.new()  # charnière à gauche
var lamp := OmniLight3D.new()
var clock := Label3D.new()
var is_open := false
var world: MineFloor
var _dragging := false
var _yaw := 0.0
var _angle := 0.0
var _tween: Tween
var glass: MeshInstance3D
var food := MicrowaveFood.new()
var pipe := MicrowavePipe.new()
var _pitch := 0.0
var _button: MeshInstance3D
var _lit: Material  # bouton allumé (commande possible) ou éteint
var _off: Material


func setup(w: MineFloor) -> void:
	world = w
	var shell := w.material(Color(0.72, 0.72, 0.7))
	var inside := w.material(Color(0.16, 0.16, 0.17))
	var t := WALL
	_part(w, Vector3(SIZE.x + 0.1, 0.04, SIZE.z + 0.06), Vector3(0, -0.02, SIZE.z / 2 + 0.03), w.material(Color(0.25, 0.24, 0.23)))
	_part(w, Vector3(SIZE.x, t, SIZE.z), Vector3(0, t / 2, SIZE.z / 2), shell)
	_part(w, Vector3(SIZE.x, t, SIZE.z), Vector3(0, SIZE.y - t / 2, SIZE.z / 2), shell)
	_part(w, Vector3(SIZE.x, SIZE.y, t), Vector3(0, SIZE.y / 2, t / 2), inside)
	_part(w, Vector3(t, SIZE.y, SIZE.z), Vector3(-SIZE.x / 2 + t / 2, SIZE.y / 2, SIZE.z / 2), shell)
	_part(w, Vector3(0.19, SIZE.y, SIZE.z), Vector3(SIZE.x / 2 - 0.095, SIZE.y / 2, SIZE.z / 2), shell)
	# Intérieur sombre et assiette ; un volume invisible empêche d'y glisser quoi que ce soit.
	_part(w, Vector3(CAVITY.x, 0.002, CAVITY.z), Vector3(CAVITY_X, t + 0.001, t + CAVITY.z / 2), inside, false)
	var plate := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.12
	cm.height = 0.012
	plate.mesh = cm
	plate.material_override = w.material(Color(0.9, 0.9, 0.88))
	plate.position = Vector3(CAVITY_X, t + 0.008, PLATE_Z)
	add_child(plate)
	var block := BoxShape3D.new()
	block.size = CAVITY
	var bcol := CollisionShape3D.new()
	bcol.shape = block
	bcol.position = Vector3(CAVITY_X, SIZE.y / 2, t + CAVITY.z / 2)
	add_child(bcol)
	# Tuyau qui descend du plafond et entre par le toit, au-dessus de l'assiette.
	var length := MineFloor.HEIGHT - position.y - SIZE.y
	pipe.position = Vector3(CAVITY_X, SIZE.y, PLATE_Z)
	pipe.build(length, w.material(Color(0.35, 0.36, 0.38)), w.material(Color(0.24, 0.24, 0.26)))
	add_child(pipe)
	var pshape := BoxShape3D.new()
	pshape.size = Vector3(MicrowavePipe.SECTION, length, MicrowavePipe.SECTION)
	var pcol := CollisionShape3D.new()
	pcol.shape = pshape
	pcol.position = pipe.position + Vector3.UP * length / 2
	add_child(pcol)
	# Panneau de commande : heure et bouton.
	var front := SIZE.z
	_lit = w.material(Color(0.9, 0.55, 0.1), true)
	_off = w.material(Color(0.42, 0.42, 0.44))
	var button := w.box(self, Vector3(0.06, 0.06, 0.03), Vector3(0.31, SIZE.y / 2 - 0.06, front + 0.015), _lit)
	_button = button.get_child(0)
	button.set_meta("press", "food")
	button.set_meta("out", Vector3.BACK)
	button.set_meta("hint", "ORDER_FOOD")
	button.set_meta("on_press", func(): food.order())
	clock.font = UiKit.TEXT_FONT
	clock.font_size = UiKit.size(16)
	clock.pixel_size = 0.003
	clock.outline_size = 0
	clock.modulate = Color(0.4, 1, 0.5)
	clock.position = Vector3(0.31, SIZE.y / 2 + 0.08, front + 0.005)
	add_child(clock)
	# Porte : charnière au bord gauche de l'ouverture ; fermée, elle est de niveau avec la façade.
	door.position = Vector3(-SIZE.x / 2 + t, SIZE.y / 2, front - DOOR.z / 2)
	add_child(door)
	var panel := MeshInstance3D.new()
	panel.mesh = Shapes.box(DOOR)
	panel.material_override = w.material(Color(0.62, 0.62, 0.6))  # un cran plus sombre que la façade : on voit le joint
	panel.position.x = DOOR.x / 2
	door.add_child(panel)
	var handle := MeshInstance3D.new()  # poignée sur le bord libre
	handle.mesh = Shapes.box(Vector3(0.025, 0.2, 0.02))
	handle.material_override = shell
	handle.position = Vector3(DOOR.x - 0.035, 0, DOOR.z / 2 + 0.01)
	door.add_child(handle)
	var body := MicrowaveDoor.new()
	body.oven = self
	var dcol := CollisionShape3D.new()
	var dshape := BoxShape3D.new()
	dshape.size = DOOR
	dcol.shape = dshape
	dcol.position.x = DOOR.x / 2
	body.add_child(dcol)
	door.add_child(body)
	glass = MeshInstance3D.new()
	var gm := Shapes.box(Vector3(0.4, 0.24, 0.01))
	glass.mesh = gm
	glass.material_override = w.material(Color(0.04, 0.04, 0.045))
	glass.position = Vector3(0.27, 0, DOOR.z / 2 + 0.004)
	door.add_child(glass)
	lamp.light_color = Color(1, 0.85, 0.55)
	lamp.light_energy = 0.0
	lamp.omni_range = 0.8
	lamp.distance_fade_enabled = true  # sans effet de loin
	lamp.distance_fade_begin = 8.0
	lamp.distance_fade_length = 3.0
	lamp.position = Vector3(CAVITY_X, SIZE.y - 0.06, PLATE_Z)
	add_child(lamp)
	add_child(food)
	food.setup(w, self)


func _part(w: MineFloor, size: Vector3, pos: Vector3, mat: Material, collide := true) -> void:
	var bm := Shapes.box(size)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	if collide:
		var shape := BoxShape3D.new()
		shape.size = size
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = pos
		add_child(col)


func _process(_delta: float) -> void:
	var now := Time.get_time_dict_from_system()
	clock.text = "%02d:%02d" % [now.hour, now.minute]
	if not _dragging:
		return
	var p := world.player
	var turn := angle_difference(p.rotation.y, _yaw) - (p.cam.rotation.x - _pitch)  # à droite ou en bas : positif (ferme)
	door.rotation.y = clampf(_angle + turn * DRAG, OPEN_ANGLE, 0.0)
	_set_open(door.rotation.y < -TAP)
	if _angle < -CLOSE_AT and door.rotation.y > -LATCH:  # ramenée tout près : elle s'enclenche
		_dragging = false
		_open(false)


## L'intérieur n'a pas de geste à tenir : rien à relâcher (le joueur appelle release() de tout ce qu'il a saisi).
func release() -> void:
	pass


## Porte (MicrowaveDoor), E ou clic maintenus : elle suit la vue (balayer à gauche ou vers le haut l'ouvre, à droite ou
## vers le bas la referme), comme la lunette des toilettes. Pendant une livraison, elle reste fermée.
func door_grab() -> void:
	if not door_usable():
		return
	if _tween:
		_tween.kill()
	_yaw = world.player.rotation.y
	_pitch = world.player.cam.rotation.x
	_angle = door.rotation.y
	_dragging = true


## Lâchée près de la fermeture, elle se referme (en claquant si elle était entrouverte) ; sinon elle reste où on la
## laisse. Un simple appui ne fait rien.
func door_release() -> void:
	if not _dragging:
		return
	_dragging = false
	if door.rotation.y > -CLOSE_AT:
		if door.rotation.y < -0.005:
			_open(false)
		else:
			door.rotation.y = 0.0
			_set_open(false)


## E sur l'intérieur (porte ouverte, panini prêt) : le prendre.
func grab() -> void:
	if usable():
		food.take()


func _set_open(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	var lit := open or food.state == MicrowaveFood.State.READY
	create_tween().tween_property(lamp, "light_energy", 0.6 if lit else 0.0, 0.3)


func _open(open: bool) -> void:
	_set_open(open)
	GameState.journal.record("prop", "microwave")
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(door, "rotation:y", OPEN_ANGLE if open else 0.0, 0.4 if open else 0.2).set_trans(Tween.TRANS_QUAD)
	if not open:
		world.sfx.at("land", global_position, -16.0, 0.4)


## Bouton allumé (commande possible) ou gris.
func button_lit(on: bool) -> void:
	_button.material_override = _lit if on else _off


## Lumière de la livraison prête : la lampe reste allumée, le hublot s'éclaire.
func glow(on: bool) -> void:
	var t := create_tween().set_parallel()
	t.tween_property(lamp, "light_energy", 0.6 if (on or is_open) else 0.0, 0.3)
	glass.material_override = w_material(Color(0.95, 0.78, 0.45) if on else Color(0.04, 0.04, 0.045))


func w_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = c.v > 0.5
	m.emission = c
	m.emission_energy_multiplier = 0.8
	return m


func door_usable() -> bool:
	return food.refusal() in ["", "-"] and not food.w.needs.busy() and food.state != MicrowaveFood.State.ORDERED


func door_hint() -> String:
	var why := food.refusal()
	if why not in ["", "-"]:
		return why
	if food.state == MicrowaveFood.State.ORDERED:
		return tr("ORDER_WAIT")
	return tr("CLOSE_DRAG") if is_open else tr("OPEN_DRAG")


func usable() -> bool:
	return is_open and food.state == MicrowaveFood.State.READY and food.refusal() == "" and not food.w.needs.busy()


func hint() -> String:
	return tr("TAKE_PANINI")
