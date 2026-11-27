class_name Microwave
extends StaticBody3D
## Passe-plat façon micro-ondes, sur une tablette contre le mur. Creux, avec une petite assiette : plus tard,
## un panini descendra du plafond par le tuyau qui arrive dans son toit. E ouvre / ferme la porte à la main
## (on ne peut rien y mettre) ; le bouton orange « commander » ne fait encore rien. L'afficheur donne l'heure
## de la machine. Origine = contre le mur, façade vers +z local.

const SIZE := Vector3(0.62, 0.38, 0.42)
const CAVITY := Vector3(0.42, 0.32, 0.39)  # à gauche ; le panneau de commande occupe la droite
const CAVITY_X := -0.08

var door := Node3D.new()  # charnière à gauche
var lamp := OmniLight3D.new()
var clock := Label3D.new()
var is_open := false


func setup(w: MineFloor) -> void:
	var shell := w.material(Color(0.72, 0.72, 0.7))
	var inside := w.material(Color(0.16, 0.16, 0.17))
	var t := 0.03  # épaisseur des parois
	_part(w, Vector3(SIZE.x + 0.1, 0.04, SIZE.z + 0.06), Vector3(0, -0.02, SIZE.z / 2 + 0.03), w.material(Color(0.25, 0.24, 0.23)))
	_part(w, Vector3(SIZE.x, t, SIZE.z), Vector3(0, t / 2, SIZE.z / 2), shell)
	_part(w, Vector3(SIZE.x, t, SIZE.z), Vector3(0, SIZE.y - t / 2, SIZE.z / 2), shell)
	_part(w, Vector3(SIZE.x, SIZE.y, t), Vector3(0, SIZE.y / 2, t / 2), inside)
	_part(w, Vector3(t, SIZE.y, SIZE.z), Vector3(-SIZE.x / 2 + t / 2, SIZE.y / 2, SIZE.z / 2), shell)
	_part(w, Vector3(0.18, SIZE.y, SIZE.z), Vector3(SIZE.x / 2 - 0.09, SIZE.y / 2, SIZE.z / 2), shell)
	# Intérieur sombre et assiette ; un volume invisible empêche d'y glisser quoi que ce soit.
	_part(w, Vector3(CAVITY.x, 0.002, CAVITY.z), Vector3(CAVITY_X, t + 0.001, SIZE.z / 2 + t / 2), inside, false)
	var plate := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1
	cm.bottom_radius = 0.08
	cm.height = 0.012
	plate.mesh = cm
	plate.material_override = w.material(Color(0.9, 0.9, 0.88))
	plate.position = Vector3(CAVITY_X, t + 0.008, 0.23)
	add_child(plate)
	var block := BoxShape3D.new()
	block.size = CAVITY
	var bcol := CollisionShape3D.new()
	bcol.shape = block
	bcol.position = Vector3(CAVITY_X, SIZE.y / 2, SIZE.z / 2 + t / 2)
	add_child(bcol)
	# Tuyau qui descend du plafond et entre par le toit, au-dessus de l'assiette.
	var pipe := MineFloor.HEIGHT - position.y - SIZE.y
	_part(w, Vector3(0.14, pipe, 0.14), Vector3(CAVITY_X, SIZE.y + pipe / 2, 0.23), w.material(Color(0.35, 0.36, 0.38)))
	# Panneau de commande : heure et bouton.
	var front := SIZE.z
	var button := w.box(self, Vector3(0.06, 0.06, 0.03), Vector3(0.22, SIZE.y / 2 - 0.06, front + 0.015), w.material(Color(0.9, 0.55, 0.1), true))
	button.set_meta("press", "food")
	button.set_meta("out", Vector3.BACK)
	button.set_meta("hint", "ORDER_FOOD")
	button.set_meta("on_press", func(): pass)  # la livraison viendra plus tard
	clock.font = UiKit.TEXT_FONT
	clock.font_size = UiKit.size(16)
	clock.pixel_size = 0.003
	clock.outline_size = 0
	clock.modulate = Color(0.4, 1, 0.5)
	clock.position = Vector3(0.22, SIZE.y / 2 + 0.08, front + 0.005)
	add_child(clock)
	# Porte : charnière sur le bord gauche, panneau et hublot sombre.
	door.position = Vector3(-SIZE.x / 2, SIZE.y / 2, front + 0.015)
	add_child(door)
	var panel := MeshInstance3D.new()
	var pm := Shapes.rounded_box(Vector3(0.44, 0.36, 0.025))
	panel.mesh = pm
	panel.material_override = shell
	panel.position.x = 0.22
	door.add_child(panel)
	var glass := MeshInstance3D.new()
	var gm := Shapes.rounded_box(Vector3(0.3, 0.2, 0.01))
	glass.mesh = gm
	glass.material_override = w.material(Color(0.04, 0.04, 0.045))
	glass.position = Vector3(0.2, 0, 0.015)
	door.add_child(glass)
	lamp.light_color = Color(1, 0.85, 0.55)
	lamp.light_energy = 0.0
	lamp.omni_range = 0.8
	lamp.distance_fade_enabled = true  # sans effet de loin
	lamp.distance_fade_begin = 8.0
	lamp.distance_fade_length = 3.0
	lamp.position = Vector3(CAVITY_X, SIZE.y - 0.06, 0.25)
	add_child(lamp)


func _part(w: MineFloor, size: Vector3, pos: Vector3, mat: Material, collide := true) -> void:
	var bm := Shapes.rounded_box(size)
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


## E : ouvre ou referme la porte ; l'intérieur s'allume porte ouverte.
func interact() -> void:
	is_open = not is_open
	GameState.journal.record("prop", "microwave")
	var t := create_tween().set_parallel()
	t.tween_property(door, "rotation:y", -1.7 if is_open else 0.0, 0.4).set_trans(Tween.TRANS_QUAD)
	t.tween_property(lamp, "light_energy", 0.6 if is_open else 0.0, 0.3)


func hint() -> String:
	return tr("CLOSE") if is_open else tr("OPEN")
