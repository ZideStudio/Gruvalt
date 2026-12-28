class_name SlotCabinet
extends RefCounted
## Caisse de la machine à sous (logique : SlotMachine ; lumières : SlotShow ; rouleaux, vitre et table des gains :
## SlotReels) : laque noire et brillante, acier anthracite, et du rouge vif : un néon qui monte d'un flanc par l'arc de la
## vitre, suit le sommet arrondi et redescend de l'autre, les flèches de la ligne de gain, la mise affichée, le pommeau du
## levier, le signe des boutons de la mise (SlotKey). Socle en deux marches, bac à pièces, trois rangées d'ampoules carrées
## autour des rouleaux et de l'afficheur.
## Origine = au sol contre le mur, façade vers +z local.

const W := 0.86  # largeur
const D := 0.62  # profondeur
const TOP := 2.11  # haut de la caisse
const CORNER := 0.16  # rayon de ses deux coins du haut, vus de face
const LIP := 0.03  # arrondi de son arête de devant
const AXIS := Vector3(0, 1.34, D - 0.17)  # axe des rouleaux et de la vitre : ils dépassent de la façade
const DECK := 1.02  # haut du bas de caisse, sous les rouleaux
const HOOD := 1.66  # bas du haut de caisse, qui porte l'afficheur
const CHEEK := 0.315  # rayon des joues qui tiennent la vitre
const CHEEK_X := 0.385  # leur milieu
const CHEEK_W := 0.06
const DISPLAY := Vector2(0.66, 0.22)
const DISPLAY_Y := 1.815
const SHEET := Vector2(0.66, 0.66 * 124.0 / 198.0)  # table des gains : pixels carrés (SlotReels.SHEET)
const SHEET_Y := 0.68
const RED := Color(1.0, 0.07, 0.06)
const SHELF := Vector3(0, 1.015, D + 0.105)  # dessus de la tablette, au milieu de ce qui dépasse de la façade
const KEY_X := 0.1  # les boutons − et +, de part et d'autre


## Demi-angle, autour de l'axe des rouleaux, de ce qui dépasse de la façade à la distance radius de cet axe.
static func half_arc(radius: float) -> float:
	return acos((D - AXIS.z) / radius)


static func build(m: SlotMachine, w: MineFloor) -> void:
	var black := w.surface("lacquer", Color(0.07, 0.07, 0.08))
	var steel := w.surface("steel", Color(0.2, 0.2, 0.22))
	var base := w.surface("iron", Color(0.16, 0.16, 0.17))
	var inside := w.material(Color(0.02, 0.02, 0.025))
	w.box(m, Vector3(W, DECK, D), Vector3(0, DECK / 2, D / 2), black)
	w.box(m, Vector3(W + 0.04, 0.1, D + 0.04), Vector3(0, 0.05, D / 2), base)
	Kiosk.mesh(m, Vector3(W + 0.1, 0.05, D + 0.08), Vector3(0, 0.025, D / 2), base)  # seconde marche du socle
	w.box(m, Vector3(W + 0.02, 0.06, 0.22), Vector3(0, 0.985, D + 0.05), steel)  # tablette sous la vitre
	# Caisson des rouleaux, ouvert sur la façade : la vitre en sort, entre deux joues de même courbe.
	var open := SlotReels.GLASS * sin(half_arc(SlotReels.GLASS))  # demi-hauteur de l'ouverture
	var low := AXIS.y - open
	var high := AXIS.y + open
	var post := W / 2 - CHEEK_X + CHEEK_W / 2
	w.box(m, Vector3(W - 0.12, HOOD - DECK, 0.05), Vector3(0, (HOOD + DECK) / 2, 0.025), inside)
	w.box(m, Vector3(W, low - DECK, 0.05), Vector3(0, (low + DECK) / 2, D - 0.025), black)
	w.box(m, Vector3(W, HOOD - high, 0.05), Vector3(0, (HOOD + high) / 2, D - 0.025), black)
	m.neon = StandardMaterial3D.new()
	m.neon.emission_enabled = true
	for s in [-1, 1]:
		w.box(m, Vector3(0.06, HOOD - DECK, D - 0.05), Vector3(s * (W / 2 - 0.03), (HOOD + DECK) / 2, (D - 0.05) / 2), black)
		w.box(m, Vector3(post, high - low, 0.05), Vector3(s * (W - post) / 2, AXIS.y, D - 0.025), black)
		_curved(m, Shapes.arc_plug(-CHEEK, half_arc(CHEEK), CHEEK_W), CHEEK, s * CHEEK_X, black)
		_neon(m, s)
	_hood(m, black)
	_display(m, w.box(m, Vector3(DISPLAY.x, DISPLAY.y, 0.02), Vector3(0, DISPLAY_Y, D + 0.005), inside), w)
	_keys(m, w)
	_frame(m, DISPLAY_Y, DISPLAY, steel)
	_frame(m, SHEET_Y, SHEET, steel)
	_tray(m, w, steel, inside)
	SlotReels.build(m, w)
	for y in [(DECK + low) / 2, (HOOD + high) / 2, TOP - 0.104]:
		_bulbs(m, y)
	m.lamp = OmniLight3D.new()
	m.lamp.position = Vector3(0, 1.5, D + 0.5)
	m.lamp.omni_range = 3.5
	m.lamp.light_volumetric_fog_energy = 0.0
	m.lamp.light_cull_mask = MineFloor.ROOM_LIGHTS  # pas au travers de la cabine fermée, juste à côté
	m.lamp.distance_fade_enabled = true  # sans effet de loin : épargne les pixels du reste de la salle
	m.lamp.distance_fade_begin = 12.0
	m.lamp.distance_fade_length = 4.0
	m.add_child(m.lamp)
	m.smoke = _smoke(w)
	m.add_child(m.smoke)
	# Levier sur l'avant du flanc droit, déjà penché vers le joueur.
	w.box(m, Vector3(0.08, 0.16, 0.16), Vector3(W / 2 + 0.035, 1.18, D - 0.1), steel)  # moyeu
	m.lever = SlotLever.new()
	m.lever.position = Vector3(W / 2 + 0.09, 1.18, D - 0.1)
	m.add_child(m.lever)
	m.lever.setup(m, w)


## Haut de caisse aux coins arrondis, qui porte l'afficheur ; sa collision suit l'arrondi de près, en deux pavés.
static func _hood(m: SlotMachine, black: Material) -> void:
	var size := Vector3(W, TOP - HOOD, D)
	var body := StaticBody3D.new()
	body.position.y = HOOD
	m.add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.crown(size, CORNER, LIP)
	mi.material_override = black
	body.add_child(mi)
	var low := size.y - CORNER * 0.6
	Kiosk.box(body, Vector3(W, low, D), Vector3(0, low / 2, D / 2))
	Kiosk.box(body, Vector3(W - CORNER * 1.1, size.y - low, D), Vector3(0, (size.y + low) / 2, D / 2))


## Pièce courbe (Shapes.arc_*, bombée, à la distance radius de l'axe) couchée autour de l'axe des rouleaux.
static func _curved(m: SlotMachine, mesh: Mesh, radius: float, x: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = AXIS + Vector3(x, 0, radius)
	mi.rotation.z = PI / 2
	m.add_child(mi)


## Moitié s (-1 ou 1) du néon : du socle au milieu du sommet, par l'arc de la joue et le coin arrondi, à égale distance du
## bord ; et sa flèche de la ligne de gain, sous la vitre.
static func _neon(m: SlotMachine, s: int) -> void:
	var out := CHEEK + 0.008
	var bow := out * sin(half_arc(out))
	_curved(m, Shapes.arc_slab(-out, half_arc(out), 0.016, 0.012, 10), out, s * CHEEK_X, m.neon)
	for y in [[0.13, 0.955], [1.01, AXIS.y - bow], [AXIS.y + bow, TOP - CORNER]]:
		Kiosk.mesh(m, Vector3(0.016, y[1] - y[0], 0.014), Vector3(s * CHEEK_X, (y[0] + y[1]) / 2, D + 0.004), m.neon)
	var turn := CORNER - W / 2 + CHEEK_X  # rayon du coin, au milieu du tube
	var center := Vector3(s * (W / 2 - CORNER), TOP - CORNER, D + 0.004)
	var to := Vector3(s, 1, 0).normalized()
	var bend := MeshInstance3D.new()
	bend.mesh = Shapes.arc_slab(-turn - 0.008, PI / 4, 0.014, 0.016, 6)
	bend.material_override = m.neon
	bend.transform = Transform3D(Basis(Vector3.BACK.cross(to), Vector3.BACK, to), center + to * (turn + 0.008))
	m.add_child(bend)
	Kiosk.mesh(m, Vector3(absf(center.x), 0.016, 0.014), Vector3(center.x / 2, center.y + turn, center.z), m.neon)
	var arrow := MeshInstance3D.new()
	var wedge := PrismMesh.new()
	wedge.size = Vector3(0.05, 0.034, 0.012)
	arrow.mesh = wedge
	arrow.material_override = m.neon
	arrow.position = AXIS + Vector3(s * (CHEEK_X - CHEEK_W / 2 - 0.017), 0, SlotReels.RADIUS + 0.016)
	arrow.rotation.z = s * PI / 2  # pointe vers les rouleaux
	m.add_child(arrow)


## Cadre d'acier autour d'un panneau de la façade.
static func _frame(m: SlotMachine, y: float, size: Vector2, steel: Material) -> void:
	for s in [-1, 1]:
		Kiosk.mesh(m, Vector3(size.x + 0.06, 0.03, 0.03), Vector3(0, y + s * (size.y / 2 + 0.015), D + 0.012), steel)
		Kiosk.mesh(m, Vector3(0.03, size.y, 0.03), Vector3(s * (size.x / 2 + 0.015), y, D + 0.012), steel)


## Bac à pièces, sous la bouche de la goulotte.
static func _tray(m: SlotMachine, w: MineFloor, steel: Material, inside: Material) -> void:
	Kiosk.mesh(m, Vector3(0.34, 0.09, 0.01), Vector3(0, 0.33, D + 0.001), inside)
	w.box(m, Vector3(0.46, 0.025, 0.13), Vector3(0, 0.2, D + 0.06), steel)
	w.box(m, Vector3(0.46, 0.08, 0.025), Vector3(0, 0.235, D + 0.125), steel)
	for s in [-1, 1]:
		Kiosk.mesh(m, Vector3(0.025, 0.08, 0.12), Vector3(s * 0.2175, 0.235, D + 0.055), steel)


## Boutons − et + de la mise, posés un peu de travers sur la tablette.
static func _keys(m: SlotMachine, w: MineFloor) -> void:
	m.signs = StandardMaterial3D.new()
	m.signs.albedo_color = Color(0.45, 0.03, 0.03)
	m.signs.emission_enabled = true
	m.signs.emission = RED
	for s in [-1, 1]:
		var key := SlotKey.new()
		key.position = SHELF + Vector3(s * KEY_X, 0, 0)
		key.rotation.y = 0.04 if s < 0 else -0.025
		m.add_child(key)
		key.setup(m, w, s)


## Rangée d'ampoules carrées à la hauteur y, chacune son matériau (SlotShow les allume une à une).
static func _bulbs(m: SlotMachine, y: float) -> void:
	for i in 7:
		var mat := StandardMaterial3D.new()
		mat.emission_enabled = true
		Kiosk.mesh(m, Vector3(0.032, 0.032, 0.02), Vector3((i - 3) * 0.1, y, D + 0.008), mat)
		m.bulbs.append(mat)


## Afficheur : un petit écran 2D (400 px/m) plutôt que des Label3D, pour le billet après la mise ou le gain. Dans une salle
## voisine, il reste éteint, figé.
static func _display(m: SlotMachine, body: Node3D, w: MineFloor) -> void:
	var s := ScreenUI.new()
	s.position.z = 0.012  # juste devant la face de l'afficheur
	body.add_child(s)
	s.setup(Vector2i((DISPLAY * 400.0).round()), DISPLAY, ScreenUI.make_theme(20, Color.BLACK, Color.BLACK, UiKit.TEXT))
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.025)
	s.root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	s.root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	center.add_child(row)
	m.bet_label = UiKit.label(row, "", SlotMachine.BET_SIZE)
	m.bet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	m.bet_bill = UiKit.icon(row, "bill", 34)
	m.bet_bill.visible = false
	if not w.rival.is_empty():
		s.bake()


## Vapeur de la surchauffe, par le haut de la caisse : un seul jet, puis plus rien.
static func _smoke(w: MineFloor) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = w.cube(0.06)
	p.material_override = w.material(Color(0.55, 0.55, 0.56))
	p.amount = 14
	p.lifetime = 2.2
	p.one_shot = true
	p.explosiveness = 0.6
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.3, 0.02, 0.15)
	p.direction = Vector3.UP
	p.spread = 15
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.45
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.position = Vector3(0, TOP + 0.03, D / 2)
	return p
