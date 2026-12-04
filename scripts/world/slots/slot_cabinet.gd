class_name SlotCabinet
extends RefCounted
## Construction de la machine à sous (logique dans SlotMachine) : caisse en laque rouge à chromes (pixels fins), socle en
## deux marches, trois rouleaux à STOPS faces aux symboles en pixel art derrière une vitre bombée qui épouse leur courbe,
## ampoules carrées autour de la vitre, afficheur de la mise cerclé de chrome au-dessus, levier à droite, table des gains
## en façade. Origine = au sol contre le mur, façade vers +z local.

const W := 0.86  # largeur
const D := 0.62  # profondeur
const TOP := 1.92  # haut de la caisse
const REEL_Y := 1.32  # axe des rouleaux
const WINDOW := Vector2(0.66, 0.32)  # ouverture de la vitre
const STOPS := 12  # faces par rouleau
const STEP := TAU / STOPS
const RADIUS := 0.26
const REEL_W := 0.2
const REEL_Z := D - 0.08 - RADIUS * 0.966  # axe des rouleaux en profondeur (0,966 = cos(STEP / 2), l'apothème)
const GLASS := RADIUS + 0.03  # rayon de la vitre, autour du même axe
const CELL := 24  # pixels d'une case des bandes : symboles en gros pixels, au plus proche

static var _glass: StandardMaterial3D


static func build(m: SlotMachine, w: MineFloor) -> void:
	var red := w.surface("enamel", Color(0.5, 0.07, 0.08))
	var dark := w.material(Color(0.06, 0.05, 0.05))
	var chrome := w.surface("steel", Color(0.72, 0.73, 0.76))
	var top := REEL_Y + WINDOW.y / 2
	var low := REEL_Y - WINDOW.y / 2
	w.box(m, Vector3(W, 1.02, D), Vector3(0, 0.51, D / 2), red)
	var base := w.surface("iron", Color(0.16, 0.16, 0.17))
	w.box(m, Vector3(W + 0.04, 0.1, D + 0.04), Vector3(0, 0.05, D / 2), base)
	Kiosk.mesh(m, Vector3(W + 0.1, 0.05, D + 0.08), Vector3(0, 0.025, D / 2), base)  # seconde marche du socle
	w.box(m, Vector3(W + 0.02, 0.06, 0.22), Vector3(0, 1.03, D + 0.05), chrome)  # tablette sous la vitre
	# Caisson des rouleaux, ouvert derrière la vitre ; le cadre chromé ferme la façade.
	for s in [-1, 1]:
		w.box(m, Vector3(0.06, 0.6, D - 0.05), Vector3(s * (W / 2 - 0.03), 1.32, (D - 0.05) / 2), red)
		w.box(m, Vector3((W - WINDOW.x) / 2, WINDOW.y, 0.05), Vector3(s * (W + WINDOW.x) / 4, REEL_Y, D - 0.025), chrome)
	w.box(m, Vector3(W - 0.12, 0.6, 0.05), Vector3(0, 1.32, 0.025), dark)
	w.box(m, Vector3(W, low - 1.02, 0.05), Vector3(0, (low + 1.02) / 2, D - 0.025), chrome)
	w.box(m, Vector3(W, 1.62 - top, 0.05), Vector3(0, (top + 1.62) / 2, D - 0.025), chrome)
	# Afficheur de la mise, en haut de la caisse.
	w.box(m, Vector3(W, TOP - 1.62, D), Vector3(0, (TOP + 1.62) / 2, D / 2), red)
	_display(m, w.box(m, Vector3(0.66, 0.22, 0.02), Vector3(0, 1.77, D + 0.005), dark), w)
	for s in [-1, 1]:  # cadre chromé de l'afficheur
		Kiosk.mesh(m, Vector3(0.72, 0.03, 0.03), Vector3(0, 1.77 + s * 0.125, D + 0.012), chrome)
		Kiosk.mesh(m, Vector3(0.03, 0.22, 0.03), Vector3(s * 0.345, 1.77, D + 0.012), chrome)
	_reels(m)
	_glass_pane(m)
	_bulbs(m, top, low)
	m.lamp = OmniLight3D.new()
	m.lamp.position = Vector3(0, 1.5, D + 0.5)
	m.lamp.omni_range = 3.5
	m.lamp.light_energy = 0.0
	m.lamp.visible = false
	m.lamp.distance_fade_enabled = true  # sans effet de loin : épargne les pixels du reste de la salle
	m.lamp.distance_fade_begin = 12.0
	m.lamp.distance_fade_length = 4.0
	m.add_child(m.lamp)
	m.smoke = _smoke(w)
	m.add_child(m.smoke)
	# Levier sur l'avant du flanc droit, déjà penché vers le joueur.
	w.box(m, Vector3(0.08, 0.16, 0.16), Vector3(W / 2 + 0.035, 1.18, D - 0.1), chrome)  # moyeu
	m.lever = SlotLever.new()
	m.lever.position = Vector3(W / 2 + 0.09, 1.18, D - 0.1)
	m.add_child(m.lever)
	m.lever.setup(m, w)
	_paytable(m)


## Rouleaux : prismes dont chaque face montre une case de la bande ; une seule texture pour les trois (une
## colonne chacun).
static func _reels(m: SlotMachine) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(CELL * 3, CELL * STOPS)
	vp.disable_3d = true
	var paper := ColorRect.new()
	paper.color = Color(0.96, 0.93, 0.85)
	paper.size = Vector2(vp.size)
	vp.add_child(paper)
	for j in 3:
		for k in STOPS:
			var s := SlotSymbol.new(m.strips[j][k])
			s.position = Vector2(j * CELL + 2, k * CELL + 2)
			s.size = Vector2.ONE * (CELL - 4)
			vp.add_child(s)
	_bake(m, vp)
	m.reel_mat = StandardMaterial3D.new()
	m.reel_mat.albedo_texture = vp.get_texture()
	m.reel_mat.emission_enabled = true
	m.reel_mat.emission_texture = vp.get_texture()
	m.reel_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.reel_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for j in 3:
		var reel := MeshInstance3D.new()
		reel.mesh = _reel_mesh(j)
		reel.material_override = m.reel_mat
		reel.position = Vector3((j - 1) * 0.22, REEL_Y, REEL_Z)
		m.add_child(reel)
		m.reels.append(reel)


## Texture fixe rendue par un SubViewport : il tourne une demi-seconde (tous les dessins, polices comprises, ont
## le temps d'arriver ; un rendu unique laissait parfois des cases blanches), puis il est figé.
static func _bake(m: SlotMachine, vp: SubViewport) -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	m.add_child(vp)
	# Minuterie liée au viewport : si l'étage disparaît avant, elle disparaît avec lui.
	vp.create_tween().tween_callback(vp.set.bind("render_target_update_mode", SubViewport.UPDATE_DISABLED)).set_delay(0.5)


## Prisme d'axe x : la face k regarde +z quand rotation.x = k × STEP ; son haut est la case k de la colonne j.
static func _reel_mesh(j: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in STOPS:
		var a := k * STEP
		st.set_normal(Vector3(0, sin(a), cos(a)))
		var corners := []
		for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var e: float = a + c[1] * STEP / 2
			var pos := Vector3(c[0] * REEL_W / 2, RADIUS * sin(e), RADIUS * cos(e))
			corners.append([pos, Vector2((j + (c[0] + 1) / 2.0) / 3.0, (k + (1 - c[1]) / 2.0) / STOPS)])
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(corners[i][1])
			st.add_vertex(corners[i][0])
	return st.commit()


## Vitre bombée autour de l'axe des rouleaux (un peu plus haute que l'ouverture : ses bords passent derrière le
## cadre). Le corps de la machine n'a que sa collision : rien n'entre dans le caisson.
static func _glass_pane(m: SlotMachine) -> void:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(0.6, 0.7, 0.75, 0.12)
		_glass.roughness = 0.05
	var pane := MeshInstance3D.new()
	pane.mesh = Shapes.arc_strip(-GLASS, asin((WINDOW.y / 2 + 0.03) / GLASS), WINDOW.x, 12)
	pane.material_override = _glass
	pane.position = Vector3(0, REEL_Y, REEL_Z + GLASS)
	pane.rotation.z = PI / 2  # l'arc tourne autour de x, comme les rouleaux
	m.add_child(pane)
	var shape := BoxShape3D.new()
	shape.size = Vector3(WINDOW.x, WINDOW.y, 0.04)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, REEL_Y, D - 0.05)
	m.add_child(col)


## Ampoules carrées sur le cadre chromé, autour de la vitre : en haut, en bas et sur les côtés (au repos, une sur trois
## plus vive court le long des rangées : SlotMachine).
static func _bulbs(m: SlotMachine, top: float, low: float) -> void:
	var spots: Array[Vector2] = []
	for y in [(top + 1.62) / 2, (low + 1.02) / 2]:
		for i in 7:
			spots.append(Vector2((i - 3) * 0.12, y))
	for s in [-1, 1]:
		for y in [REEL_Y - 0.12, REEL_Y, REEL_Y + 0.12]:
			spots.append(Vector2(s * (W + WINDOW.x) / 4, y))
	for p in spots:
		var bulb := MeshInstance3D.new()
		bulb.mesh = Shapes.box(Vector3(0.036, 0.036, 0.02))
		var bm := StandardMaterial3D.new()
		bm.emission_enabled = true
		bulb.material_override = bm
		bulb.position = Vector3(p.x, p.y, D + 0.008)
		m.add_child(bulb)
		m.bulbs.append(bm)


## Afficheur : un petit écran 2D (400 px/m) plutôt que des Label3D, pour le billet après la mise ou le gain ; la
## combinaison en dessous. Dans une salle voisine, il reste éteint, figé.
static func _display(m: SlotMachine, body: Node3D, w: MineFloor) -> void:
	var s := ScreenUI.new()
	s.position.z = 0.012  # juste devant la face de l'afficheur
	body.add_child(s)
	s.setup(Vector2i(264, 88), Vector2(0.66, 0.22), ScreenUI.make_theme(20, Color.BLACK, Color.BLACK, UiKit.TEXT))
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.025)
	s.root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	s.root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -6)
	center.add_child(column)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	m.bet_label = UiKit.label(row, "", 36)
	m.bet_bill = UiKit.icon(row, "bill", 34)
	m.bet_bill.visible = false
	m.info_label = UiKit.label(column, "", 20)
	m.info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not w.rival.is_empty():
		s.bake()


## Fumée de surchauffe, par le haut de la caisse.
static func _smoke(w: MineFloor) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = w.cube(0.06)
	p.material_override = w.material(Color(0.55, 0.55, 0.56))
	p.amount = 14
	p.lifetime = 2.2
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


## Table des gains imprimée sous la tablette : deux colonnes de combinaisons et leur multiplicateur.
static func _paytable(m: SlotMachine) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 160)
	vp.disable_3d = true
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.04, 0.04)
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.position = Vector2(4, 4)
	grid.add_theme_constant_override("h_separation", 6)
	vp.add_child(grid)
	for pay in SlotOdds.pays():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		for s in pay[0]:
			var sym := SlotSymbol.new(s)
			sym.custom_minimum_size = Vector2(22, 22)
			row.add_child(sym)
		var l := Label.new()
		l.text = "×%d" % pay[1]
		l.custom_minimum_size.x = 50
		l.add_theme_font_size_override("font_size", UiKit.size(15))
		l.add_theme_color_override("font_color", Color(1, 0.82, 0.35))
		row.add_child(l)
		grid.add_child(row)
	_bake(m, vp)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = vp.get_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.62, 0.3875)
	sheet.mesh = quad
	sheet.material_override = mat
	sheet.position = Vector3(0, 0.6, D + 0.004)
	m.add_child(sheet)
