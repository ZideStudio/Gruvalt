class_name ElevatorCabin
extends RefCounted
## Construction de la cabine (la logique est dans Elevator), dimensionnée par Elevator.HALF : parois habillées de
## panneaux d'inox aux teintes légèrement inégales (joints, rivets, plinthe, main courante, taches et rayures
## tirées au hasard mais identiques à chaque partie), portes vitrées télescopiques rangées dans les montants,
## plafonnier, miroir, écrans, pavé en grille 3 × 3 avec braille, boutons fermer / ouvrir et urgence, tableau
## électrique ; les bouches d'aspiration au sol sont construites par CabinPurge. Tient aussi ses écrans à jour.
## Les commandes restent à taille humaine : seule la cabine est agrandie.

## Rangées du pavé, de haut en bas : le « - » seul, les chiffres en 3 × 3, urgence / 0 / valider, puis les portes.
const KEYS := [["-"], ["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["alarm", "0", "OK"], ["close", "open"]]
const KEY_STEP := 0.16  # écart entre deux touches d'une rangée (le braille tient entre elles)
const LABELS := {"close": "><", "open": "<>", "alarm": "!"}
## Points braille de chaque touche : 1-2-3 = colonne gauche de haut en bas, 4-5-6 = colonne droite.
const BRAILLE := {
	"1": [1], "2": [1, 2], "3": [1, 4], "4": [1, 4, 5], "5": [1, 5], "6": [1, 2, 4], "7": [1, 2, 4, 5],
	"8": [1, 2, 5], "9": [2, 4], "0": [2, 4, 5], "-": [3, 6], "OK": [1, 3, 5],
	"close": [1, 4], "open": [1, 3, 5], "alarm": [1, 2, 3, 4, 5, 6],
}
const WALL := 0.1  # épaisseur des parois
const PANEL := 0.02  # épaisseur des panneaux d'habillage
const KICK := 0.3  # hauteur de la plinthe
const DOT := 0.012  # écart entre points braille
const SEED := 1337  # le « hasard » des imperfections est le même à chaque partie


@warning_ignore("integer_division")
static func build(e: Elevator, w: MineFloor) -> void:
	var cabin := e.cabin
	var h := Elevator.HALF
	var shell := w.surface("cabin", Color(0.22, 0.22, 0.23))
	var dark := w.material(Color(0.05, 0.05, 0.06))
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	w.box(cabin, Vector3(h.x * 2, 0.2, h.z * 2), Vector3(0, -0.1, 0), w.surface("plate", Color(0.4, 0.42, 0.45)))
	w.box(cabin, Vector3(h.x * 2, 0.2, h.z * 2), Vector3(0, h.y + 0.1, 0), shell)
	w.box(cabin, Vector3(h.x * 2, h.y, WALL), Vector3(0, h.y / 2, -h.z + WALL / 2), shell)
	var pocket := h.x - WALL - Elevator.DOOR_W / 2  # largeur du montant, où se rangent les portes
	for s in [-1, 1]:
		w.box(cabin, Vector3(WALL, h.y, h.z * 2), Vector3(s * (h.x - WALL / 2), h.y / 2, 0), shell)
		w.box(cabin, Vector3(pocket, h.y, WALL), Vector3(s * (Elevator.DOOR_W / 2 + pocket / 2), h.y / 2, h.z - WALL / 2), w.surface("cabin", Color(0.4, 0.42, 0.45)))
	w.box(cabin, Vector3(Elevator.DOOR_W, h.y - Elevator.DOOR_H, WALL), Vector3(0, (h.y + Elevator.DOOR_H) / 2, h.z - WALL / 2), w.surface("cabin", Color(0.4, 0.42, 0.45)))
	# Habillage : fond, gauche, droite. along × UP = normale (vers l'intérieur), pour orienter les décors.
	var walls := [
		[Vector3(0, 0, -h.z + WALL), Vector3.RIGHT, Vector3.BACK, h.x - WALL],
		[Vector3(-h.x + WALL, 0, 0), Vector3.FORWARD, Vector3.RIGHT, h.z - WALL],
		[Vector3(h.x - WALL, 0, 0), Vector3.BACK, Vector3.LEFT, h.z - WALL],
	]
	var rivets := PackedVector3Array()
	for wall in walls:
		_clad(cabin, w, rng, wall[0], wall[1], wall[2], wall[3], rivets)
	_multimesh(cabin, rivets, Shapes.box(Vector3.ONE * 0.014), w.surface("steel", Color(0.6, 0.62, 0.65)))
	# Main courante sur le fond et à gauche (à droite, le pavé).
	var rail := w.surface("steel", Color(0.62, 0.64, 0.67))
	w.box(cabin, Vector3((h.x - WALL) * 1.8, 0.045, 0.045), Vector3(0, 0.95, -h.z + WALL + PANEL + 0.06), rail)
	w.box(cabin, Vector3(0.045, 0.045, (h.z - WALL) * 1.6), Vector3(-h.x + WALL + PANEL + 0.06, 0.95, 0), rail)
	# Grille d'aération au plafond, près du fond.
	w.box(cabin, Vector3(0.7, 0.02, 0.32), Vector3(0, h.y - 0.01, -h.z * 0.5), dark)
	for k in 6:
		w.box(cabin, Vector3(0.66, 0.012, 0.02), Vector3(0, h.y - 0.025, -h.z * 0.5 - 0.12 + k * 0.048), w.material(Color(0.3, 0.3, 0.32)))
	_doors(e, w)
	_light(e, w)
	_screens(e, w, dark)
	_mirror(cabin, w)
	_keypad(cabin, w, w.surface("steel", Color(0.6, 0.62, 0.65)))
	var fuses := FuseBox.new()
	fuses.position = Vector3(0.95, 1.55, -h.z + WALL + PANEL + 0.002)  # sur le fond, à droite de l'écran
	fuses.rotation.z = 0.02
	cabin.add_child(fuses)
	fuses.setup(w, e == w.elevator)
	e.fuses = fuses
	CabinSkin.apply(e, w)  # décor du skin de l'ascenseur
	CabinLight.build(e)
	CabinLight.seal(e)  # tout est bâti : au calque de la cabine


## Une paroi : plinthe, trois panneaux de teinte un peu différente séparés par des joints, rivets aux coins,
## puis quelques taches et rayures posées au hasard.
static func _clad(cabin: Node3D, w: MineFloor, rng: RandomNumberGenerator, face: Vector3, along: Vector3, normal: Vector3, half: float, rivets: PackedVector3Array) -> void:
	var h := Elevator.HALF
	var thick := normal.abs() * PANEL
	w.box(cabin, along.abs() * half * 2 + Vector3.UP * KICK + thick, face + Vector3.UP * KICK / 2 + normal * PANEL / 2, w.surface("plate", Color(0.32, 0.33, 0.35)))
	var gap := 0.012
	var width := (half * 2 - gap * 2) / 3
	var top := h.y - 0.12
	for k in 3:
		var mid := -half + width / 2 + k * (width + gap)
		var tint := Color(0.86, 0.86, 0.84).darkened(rng.randf_range(-0.04, 0.08))
		var center := face + along * mid + Vector3.UP * (KICK + top) / 2 + normal * PANEL / 2
		w.box(cabin, along.abs() * width + Vector3.UP * (top - KICK - gap) + thick, center, w.surface("cabin", tint))
		for sx in [-1, 1]:
			for sy in [KICK + 0.06, top - 0.06]:
				rivets.append(face + along * (mid + sx * (width / 2 - 0.05)) + Vector3.UP * sy + normal * (PANEL + 0.004))
	var basis := Basis(along, Vector3.UP, normal)
	for t in rng.randi_range(4, 7):  # taches de crasse
		_decal(cabin, basis, face + along * rng.randf_range(-half, half) * 0.9 + Vector3.UP * rng.randf_range(KICK, top) + normal * (PANEL + 0.002),
				Vector2(rng.randf_range(0.06, 0.35), rng.randf_range(0.04, 0.25)), rng.randf() * TAU, Color(0.12, 0.1, 0.08, rng.randf_range(0.15, 0.4)))
	for t in rng.randi_range(6, 10):  # rayures claires
		_decal(cabin, basis, face + along * rng.randf_range(-half, half) * 0.9 + Vector3.UP * rng.randf_range(0.6, 1.8) + normal * (PANEL + 0.003),
				Vector2(rng.randf_range(0.08, 0.3), 0.004), rng.randf_range(-0.6, 0.6), Color(0.95, 0.95, 0.95, rng.randf_range(0.25, 0.5)))


## Aplat translucide plaqué sur une paroi (tache, rayure), tourné de angle autour de la normale.
static func _decal(cabin: Node3D, basis: Basis, pos: Vector3, size: Vector2, angle: float, c: Color) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.9
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = m
	mi.transform = Transform3D(basis * Basis(Vector3.BACK, angle), pos)
	cabin.add_child(mi)
	mi.add_to_group("detail_1")


static func _multimesh(cabin: Node3D, points: PackedVector3Array, mesh: Mesh, mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = points.size()
	for k in points.size():
		mm.set_instance_transform(k, Transform3D(Basis(), points[k]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	cabin.add_child(mmi)


## Portes vitrées : deux panneaux par côté ; le central court deux fois plus loin, les deux finissent empilés
## dans le montant (z décalés, donc pas de faces confondues).
static func _doors(e: Elevator, w: MineFloor) -> void:
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.6, 0.8, 0.9, 0.2)
	glass_mat.roughness = 0.05
	glass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED  # pas de point brillant du plafonnier dans les vitres
	glass_mat.metallic_specular = 0.0  # ni son reflet
	var panel := Elevator.DOOR_W / 4
	var z := Elevator.HALF.z - WALL / 2
	for side in [-1, 1]:
		for k in 2:
			var closed_x: float = side * (panel / 2 + panel * k)
			var g := w.box(e.cabin, Vector3(panel, Elevator.DOOR_H, 0.05), Vector3(closed_x, Elevator.DOOR_H / 2, z + 0.02 - 0.035 * k), glass_mat)
			g.set_meta("closed_x", closed_x)
			g.set_meta("open_x", side * (Elevator.DOOR_W / 2 + panel / 2 + 0.015))  # rangées dans le montant, sans affleurer
			e.glass.append(g)


## Plafonnier rond : la source visible de la lumière ; Elevator fait suivre son émission à la lampe.
static func _light(e: Elevator, w: MineFloor) -> void:
	var y := Elevator.HALF.y
	for part in [[0.4, 0.03, y - 0.015, w.material(Color(0.55, 0.56, 0.58))], [0.33, 0.03, y - 0.03, e.fixture_mat]]:
		var cm := CylinderMesh.new()
		cm.top_radius = part[0]
		cm.bottom_radius = part[0]
		cm.height = part[1]
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = part[3]
		mi.position.y = part[2]
		e.cabin.add_child(mi)
	e.fixture_mat.emission_enabled = true
	e.lamp.position = Vector3(0, y - 0.25, 0)
	e.lamp.omni_range = 6
	e.lamp.light_energy = 0.8
	e.lamp.light_cull_mask = MineFloor.CABIN  # CabinLight ; l'étage de maintenance, au passage, reste noir
	e.cabin.add_child(e.lamp)


## Écrans : objectif (fond), étage courant (au-dessus de la porte), saisie (au-dessus du pavé).
static func _screens(e: Elevator, w: MineFloor, dark: Material) -> void:
	var h := Elevator.HALF
	var face := h.x - WALL - PANEL
	var big := w.box(e.cabin, Vector3(1.3, 0.34, 0.02), Vector3(0, 2.4, -h.z + WALL + PANEL + 0.01), dark)
	_price(e, big)
	var lintel := w.box(e.cabin, Vector3(0.36, 0.16, 0.02), Vector3(0, (h.y + Elevator.DOOR_H) / 2, h.z - WALL - 0.01), dark)
	var led := Color(1, 0.3, 0.2)
	_label(lintel, e.screen_level, 34, 0.003, led, Vector3(0, 0, -0.015), PI)  # décalé par la flèche, à sa gauche
	e.arrow.modulate = led
	e.arrow.number = e.screen_level
	e.arrow.position = Vector3(0.115, 0.008, -0.015)
	e.arrow.rotation.y = PI
	lintel.add_child(e.arrow)
	var small := w.box(e.cabin, Vector3(0.02, 0.18, 0.5), Vector3(face - 0.01, 2.02, 0), dark)
	var green := Color(0.4, 1, 0.5)
	_label(small, e.screen_floor, 18, 0.0025, green, Vector3(-0.015, 0.04, 0), -PI / 2)
	var prompt := Label3D.new()
	prompt.text = ">"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label(small, prompt, 18, 0.0025, green, Vector3(-0.015, -0.04, -0.22), -PI / 2)
	_label(small, e.screen_entry, 18, 0.0025, green, Vector3(-0.015, -0.04, 0), -PI / 2)


## Pavé sur la paroi +x, rangées centrées ; le braille de chaque touche est à sa gauche.
@warning_ignore("integer_division")
static func _keypad(cabin: Node3D, w: MineFloor, metal: Material) -> void:
	var face := Elevator.HALF.x - WALL - PANEL
	var dots := PackedVector3Array()
	for row in KEYS.size():
		for col in KEYS[row].size():
			var key: String = KEYS[row][col]
			var y: float = 1.8 - row * 0.12
			var z: float = (col - (KEYS[row].size() - 1) / 2.0) * KEY_STEP
			var c := Color(0.75, 0.1, 0.08) if key == "alarm" else Color(0.05, 0.05, 0.06)
			var b := w.box(cabin, Vector3(0.04, 0.1, 0.1), Vector3(face - 0.02, y, z), w.material(c, key == "alarm"))
			b.set_meta("press", key)
			b.set_meta("out", Vector3.LEFT)
			if key in ["close", "open"]:  # au 0, portes grandes ouvertes : plus de courant, elles se tirent à la main
				b.set_meta("locked", func(): return CabinPower.by_hand(w.elevator) if is_instance_valid(w.elevator) else "")
			if key == "OK":  # la cabine ne partirait pas (tableau ouvert, fusibles…) : CabinPower.ok_lock
				b.set_meta("locked", func(): return CabinPower.ok_lock(w.elevator) if is_instance_valid(w.elevator) else "")
			var l := Label3D.new()
			l.text = LABELS.get(key, key)
			_label(b, l, 20, 0.002, Color.WHITE, Vector3(-0.025, 0, 0), -PI / 2)
			var cell_z: float = z - KEY_STEP / 2
			for d in BRAILLE[key]:
				var dc: int = (d - 1) / 3
				var dr: int = (d - 1) % 3
				dots.append(Vector3(face - 0.0015, y + DOT - dr * DOT, cell_z + (dc - 0.5) * DOT))
	_multimesh(cabin, dots, Shapes.box(Vector3.ONE * 0.007), metal)


static func _label(parent: Node3D, l: Label3D, size: int, pixel: float, c: Color, pos: Vector3, yaw: float) -> void:
	l.font = UiKit.TEXT_FONT
	l.font_size = UiKit.size(size)
	l.pixel_size = pixel
	l.modulate = c
	l.outline_size = 0
	l.position = pos
	l.rotation.y = yaw
	parent.add_child(l)


## Écran de l'objectif, au fond : le prix de l'étage suivant puis le billet, centrés, en orange sur fond sombre ; dessous, les
## missions de l'étage finies (les autres sont perdues en montant).
static func _price(e: Elevator, big: Node3D) -> void:
	var s := e.screen_price
	s.position.z = 0.012  # juste devant la face de l'écran
	big.add_child(s)
	s.setup(Vector2i(390, 102), Vector2(1.3, 0.34), ScreenUI.make_theme(36, Color.BLACK, Color.BLACK, Color(1, 0.75, 0.3)))
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.025)
	s.root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	s.root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -4)
	center.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	row.add_child(e.price_label)
	UiKit.icon(row, "bill", 44).visible = false
	e.missions_label.add_theme_font_size_override("font_size", 20)
	e.missions_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.missions_label.visible = false
	col.add_child(e.missions_label)


## Faux miroir sale sur la paroi gauche, face au clavier, dans un cadre en inox.
static func _mirror(cabin: Node3D, w: MineFloor) -> void:
	var x := -(Elevator.HALF.x - WALL - PANEL) + 0.01
	var mirror := Mirror.new()
	mirror.position = Vector3(x, 1.75, 0)  # centré, au-dessus de la main courante
	mirror.rotation.y = PI / 2  # face au clavier (+x)
	cabin.add_child(mirror)
	mirror.setup(Vector2(0.9, 1.4))
	var frame := w.material(Color(0.6, 0.62, 0.65))
	for s in [-1, 1]:
		w.box(cabin, Vector3(0.03, 0.04, 0.98), Vector3(x, 1.75 + s * 0.72, 0), frame)
		w.box(cabin, Vector3(0.03, 1.48, 0.04), Vector3(x, 1.75, s * 0.47), frame)


## Écrans, à chaque frame : étage traversé et sens, message ou étage courant, saisie, objectif (prix de l'étage suivant).
static func screens(e: Elevator) -> void:
	var f := Shaft.floor_at(e.cabin.position.y)
	if e.screen_level.visible:
		e.arrow.track(e.cabin.position.y)
	if f != e._shown_floor:
		_slide(e, f)
	e.screen_floor.text = e._message if e._message_time > 0.0 else e.tr("YOU_ARE_ON") % GameState.floor_num
	e.screen_entry.text = e.entry
	var top: int = GameState.max_floor
	var price := ""  # caché (voir Elevator) : porte pas encore refermée derrière soi, ou boss vivant
	if GameState.objective_seen and not (Economy.is_boss(top) and not GameState.boss_beaten(top)):
		var cost := GameState.unlock_price(top)  # rien au-dessus d'un boss battu : l'étage est débloqué
		price = "%d : %s" % [top + 1, UiKit.money(cost) if cost > 0.0 else e.tr("UNLOCKED")]
	CabinPower.colors(e)
	if CabinPower.price(e):
		e.missions_label.visible = false
		return
	var k := FloorMissions.tally() if not price.is_empty() else Vector2i.ZERO
	if k != e._missions:
		e._missions = k
		e.missions_label.visible = k.y > 0
		e.missions_label.text = e.tr("CABIN_MISSIONS") % [k.x, k.y]
		e.missions_label.modulate = Color.WHITE if k.x >= k.y else Color(1, 1, 1, 0.6)
	if e.price_label.text != price:  # l'écran 2D ne se remet en page qu'au changement
		e.price_label.text = price
		e.price_label.get_parent().get_child(1).visible = not price.is_empty() and GameState.unlock_price(top) > 0.0  # le billet


## Indicateur d'étage : le nouveau numéro glisse depuis le sens du trajet.
static func _slide(e: Elevator, f: int) -> void:
	var label := e.screen_level
	var dir := signf(f - e._shown_floor)
	e._shown_floor = f
	label.text = str(f)
	label.position.y = -0.03 * dir
	label.modulate.a = 0.0
	var t := label.create_tween().set_parallel()
	t.tween_property(label, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 1.0, 0.2)
