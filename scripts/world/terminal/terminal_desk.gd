class_name TerminalDesk
extends RefCounted
## Machine du terminal (Terminal), au milieu de la borne (Kiosk) : un gros bloc d'acier peint, montants carrés
## aux coins, l'écran au fond d'une niche cerclée de métal sombre, un clavier en saillie dessous (trois rangées, caractères
## brouillés comme ceux du terminal), « GRUVALT » gravé dans la façade, des ouïes en haut et deux conduites carrées à
## bagues qui partent dans le mur (comme le conduit du collecteur).

const NICHE := Vector2(Terminal.HEAD.x + 0.08, 1.0)  # ouverture de la niche de l'écran
const NICHE_Y := 1.48  # son milieu
const HEAD_AT := Vector3(0, 1.0, 0.045)  # pied de la tête de l'écran, au fond de la niche
const KEYS := [12, 11, 12]  # touches par rangée (du fond vers le joueur) : disposition symétrique
const PITCH := 0.1  # pas des touches
const ROW := 0.075  # écart des rangées
const KEY := Vector3(0.082, 0.022, 0.058)
const GLYPH_PX := 0.005  # taille d'un pixel des caractères (m)


static func build(t: Terminal, w: MineFloor) -> void:
	var front := Kiosk.D / 2
	Kiosk.shell(t, w, Kiosk.CENTER, Vector2(0, NICHE_Y), NICHE, Kiosk.D - 0.1, true)
	Kiosk.frame(t, Vector2(0, NICHE_Y), NICHE, 0.05, w.material(Kiosk.METAL))
	Kiosk.rivets(t, w, Vector2(0, 0.5), Vector2(Kiosk.CENTER.x - 0.14, 0.64))
	var post := Vector3(0.06, Kiosk.CENTER.y - Kiosk.PLINTH, 0.06)
	for s in [-1, 1]:  # montants des coins de la façade
		Kiosk.mesh(t, post, Vector3(s * (Kiosk.CENTER.x / 2 - 0.03), Kiosk.PLINTH + post.y / 2, front - 0.015), w.material(Kiosk.METAL))
	var top := Node3D.new()  # ouïes du haut, conduites vers le mur
	t.add_child(top)
	var metal := w.material(Kiosk.METAL)
	for k in 6:
		Kiosk.mesh(top, Vector3(0.16, 0.016, 0.012), Vector3((k - 2.5) * 0.22, 2.09, front + 0.004), metal)
	for s in [-1, 1]:
		_pipe(top, w, Vector3(s * 0.55, 2.15, -0.18), Vector3(s * 0.55, 2.5, -0.18))
		_pipe(top, w, Vector3(s * 0.55, 2.5, -0.18), Vector3(s * 0.55, 2.5, -front - 0.15))
	w.look.detail(top, 2)
	_engrave(t, Vector3(0, 0.46, front))
	_keyboard(t, w, Vector3(-0.02, 0.86, front + 0.13))


## Tête qui porte l'écran, au fond de la niche, à peine penchée en arrière. La niche reste ouverte : le bouton dépasse
## de la tête et reste visable.
static func head(t: Terminal, w: MineFloor) -> Node3D:
	var h := Node3D.new()
	h.position = HEAD_AT
	h.rotation.x = -0.1
	t.add_child(h)
	var at := Vector3(0, Terminal.HEAD.y / 2, 0)
	Kiosk.mesh(h, Terminal.HEAD, at, w.surface("iron", Color(0.16, 0.16, 0.18)))
	var shape := BoxShape3D.new()
	shape.size = Terminal.HEAD
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = h.transform * Transform3D(Basis(), at)
	t.add_child(col)
	return h


## Conduite droite de a à b, section carrée, bague à chaque bout, coude en cube au départ.
static func _pipe(parent: Node3D, w: MineFloor, a: Vector3, b: Vector3) -> void:
	var mat := w.material(Kiosk.METAL.lightened(0.08))
	var up := (b - a).normalized()
	var turn := Basis(Quaternion(Vector3.UP, up))
	var duct := Kiosk.mesh(parent, Vector3(0.08, a.distance_to(b), 0.08), (a + b) / 2, mat)
	duct.basis = turn
	for p in [a + up * 0.08, b - up * 0.03]:
		Kiosk.mesh(parent, Vector3(0.11, 0.03, 0.11), p, w.material(Kiosk.METAL)).basis = turn
	Kiosk.mesh(parent, Vector3.ONE * 0.1, a, mat)


## « GRUVALT » gravé : creux sombre, son arête basse qui accroche la lumière ; discret, éclairé comme la façade.
static func _engrave(t: Terminal, at: Vector3) -> void:
	for k in 2:
		var l := Label3D.new()
		l.text = "GRUVALT"
		l.font = UiKit.LOGO_FONT
		l.font_size = 64
		l.pixel_size = 0.0028
		l.outline_size = 0
		l.shaded = true
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # un nom
		var paint: Color = RoomSkin.kiosk(t.world)[0]
		l.modulate = Color(paint.lightened(0.22), 0.6) if k == 0 else Color(paint.darkened(0.6), 0.8)
		l.position = at + (Vector3(0, -0.003, 0.001) if k == 0 else Vector3(0, 0, 0.002))
		t.add_child(l)


## Clavier en saillie, un peu penché vers le joueur : plateau, équerres, touches (MultiMesh) et leurs caractères
## brouillés, pixels clairs tirés une fois pour toutes, sur une seule texture posée sur les touches.
static func _keyboard(t: Terminal, w: MineFloor, at: Vector3) -> void:
	var board := Node3D.new()
	board.position = at
	board.rotation = Vector3(0.12, 0.015, 0)
	t.add_child(board)
	var metal := w.material(Kiosk.METAL)
	var plate := Vector3(1.36, 0.05, 0.26)
	Kiosk.mesh(board, plate, Vector3.ZERO, metal)
	Kiosk.box(t, plate + Vector3(0, 0.02, 0), at)
	for s in [-1, 1]:  # équerres
		Kiosk.mesh(t, Vector3(0.05, 0.11, 0.17), Vector3(s * 0.55, at.y - 0.075, Kiosk.D / 2 + 0.085), metal)
	var spots := []
	for r in KEYS.size():
		for k in KEYS[r]:
			spots.append(Vector3((k - (KEYS[r] - 1) / 2.0) * PITCH, plate.y / 2 + KEY.y / 2, (r - 1) * ROW))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Shapes.box(KEY)
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i]))
	var keys := MultiMeshInstance3D.new()
	keys.multimesh = mm
	keys.material_override = w.material(Color(0.2, 0.21, 0.22))
	board.add_child(keys)
	var size := Vector2(1.3, 0.22)
	var glyphs := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	glyphs.mesh = pm
	glyphs.material_override = _glyphs(spots, size)
	glyphs.position.y = plate.y / 2 + KEY.y + 0.0012
	board.add_child(glyphs)


## Texture des caractères : un motif de 4 × 5 pixels au milieu de chaque touche, le reste transparent. Disposition
## symétrique : le sens de la texture sur le plan n'y change rien.
static func _glyphs(spots: Array, size: Vector2) -> StandardMaterial3D:
	var img := Image.create(roundi(size.x / GLYPH_PX), roundi(size.y / GLYPH_PX), false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # le même clavier partout
	for p in spots:
		var cx := roundi((p.x + size.x / 2) / GLYPH_PX)
		var cy := roundi((p.z + size.y / 2) / GLYPH_PX)
		var lit := 0
		while lit < 6:  # jamais une touche presque vide
			lit = 0
			for x in 4:
				for y in 5:
					var on := rng.randf() < 0.5
					img.set_pixel(cx - 2 + x, cy - 2 + y, Color.WHITE if on else Color(0, 0, 0, 0))
					lit += int(on)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(0.72, 0.8, 0.82)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	CelShading.toon(m)
	return m
