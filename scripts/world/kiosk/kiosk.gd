class_name Kiosk
extends RefCounted
## Grande borne contre le mur du terminal (+x), d'un seul tenant : à gauche le collecteur de stockage
## (StorageCollector), au milieu la machine du terminal (Terminal, son décor : TerminalDesk), à droite la zone de
## livraison (Dispenser), qui expulse les pépites gagnées aux missions. Chaque partie est une coque d'acier peint (métal
## brossé en pixels, sans panneaux) creusée d'une ouverture profonde (shell) : bouche du
## stockage, niche de l'écran, goulotte de la livraison ; marche en retrait autour de l'ouverture, bandes « danger » au socle. Origine de chaque
## partie : au sol, au milieu de sa largeur, l'avant vers +z local. Un peu de biais et décollée du mur, comme le reste
## du mobilier.

const D := 0.8  # profondeur de la borne
const CENTER := Vector2(1.95, 2.15)  # machine du terminal : largeur, hauteur
const TOWER := Vector2(0.62, 1.72)  # colonnes du stockage et de la livraison
const PLINTH := 0.08  # socle sombre, en retrait
const GAP := 0.015  # jour entre deux parties
const PAINT := Color(0.11, 0.3, 0.31)  # acier sarcelle
const TRIM := Color(0.85, 0.65, 0.12)  # liseré jaune
const METAL := Color(0.13, 0.14, 0.15)  # pièces sombres : cadres, socle, plateau
const INNER := Color(0.07, 0.08, 0.085)  # parois d'une ouverture, de plus en plus sombres vers le fond
const VOID := Color(0.012, 0.012, 0.014)
const HAZARD := Color(0.95, 0.72, 0.1)  # bandes du socle, jaunes comme celles de la livraison
const STEP := 0.025  # marche en retrait autour d'une ouverture


## Pose la borne dans la salle de demi-côté r ; renseigne w.terminal, w.storage et w.dispenser dans notre salle.
static func build(w: MineFloor, r: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(r - D / 2 - 0.07, 0, 0.05)
	root.rotation.y = -PI / 2 + 0.025  # face à la salle
	w.level.add_child(root)
	var side := (CENTER.x + TOWER.x) / 2 + GAP
	var term := Terminal.new()
	root.add_child(term)
	term.setup(w)
	var bin := StorageCollector.new()
	bin.position = Vector3(-side, 0, 0.012)
	bin.rotation.y = 0.02
	root.add_child(bin)
	bin.setup(w)
	var out := Dispenser.new()
	out.position = Vector3(side, 0, -0.01)
	out.rotation.y = -0.015
	root.add_child(out)
	out.setup(w)
	if w.rival.is_empty():
		w.storage = bin
		w.terminal = term
		w.dispenser = out


## Coque d'une partie (size : largeur, hauteur ; profondeur D) creusée d'une ouverture hole centrée en at, profonde
## de deep : pans autour de l'ouverture, fond noir, parois intérieures qui foncent vers le fond (on croit voir loin
## dedans), socle en retrait. collide : collisions pan par pan (la niche reste ouverte : on vise ce qu'elle abrite) ;
## sinon une seule boîte pleine, à ajouter par l'appelant (box).
static func shell(body: Node3D, w: MineFloor, size: Vector2, at: Vector2, hole: Vector2, deep: float, collide: bool) -> void:
	var paint := w.surface("iron", RoomSkin.kiosk(w)[0])  # skin de la salle
	var half := size.x / 2
	var x0 := at.x - hole.x / 2
	var x1 := at.x + hole.x / 2
	var y0 := at.y - hole.y / 2
	var y1 := at.y + hole.y / 2
	var pieces := [
		[Vector3(size.x, y0 - PLINTH, D), Vector3(0, (PLINTH + y0) / 2, 0), paint],
		[Vector3(size.x, size.y - y1, D), Vector3(0, (y1 + size.y) / 2, 0), paint],
		[Vector3(x0 + half, hole.y, D), Vector3((x0 - half) / 2, at.y, 0), paint],
		[Vector3(half - x1, hole.y, D), Vector3((x1 + half) / 2, at.y, 0), paint],
		[Vector3(hole.x, hole.y, D - deep), Vector3(at.x, at.y, -deep / 2), w.material(VOID)],  # fond
		[Vector3(size.x - 0.05, PLINTH, D - 0.07), Vector3(0, PLINTH / 2, -0.01), w.material(METAL)],
	]
	for p in pieces:
		var mi := mesh(body, p[0], p[1], p[2])
		if p[2] == paint:
			mi.set_meta("skin_paint", true)  # RoomSkin.refresh la repeint
		if collide:
			box(body, p[0], p[1])
	mesh(body, Vector3(size.x - 0.05, 0.04, 0.01), Vector3(0, PLINTH / 2, (D - 0.07) / 2 - 0.004), w.surface("hazard", HAZARD))
	var metal := w.material(METAL)
	for s in [-1, 1]:  # marche en retrait, juste dans l'ouverture
		mesh(body, Vector3(hole.x, STEP, 0.05), Vector3(at.x, at.y + s * (hole.y / 2 - STEP / 2), D / 2 - 0.025), metal)
		mesh(body, Vector3(STEP, hole.y - 2 * STEP, 0.05), Vector3(at.x + s * (hole.x / 2 - STEP / 2), at.y, D / 2 - 0.025), metal)
	var len := deep / 2
	for k in 2:  # parois : avant, puis fond plus sombre
		var mat := w.material(INNER.darkened(0.55 * k))
		var z := D / 2 - len / 2 - k * len
		for s in [-1, 1]:
			mesh(body, Vector3(0.012, hole.y, len), Vector3(at.x + s * (hole.x / 2 - 0.006), at.y, z), mat)
			mesh(body, Vector3(hole.x - 0.024, 0.012, len), Vector3(at.x, at.y + s * (hole.y / 2 - 0.006), z), mat)


## Cadre en relief autour d'une ouverture (barres de section bar), sur la face avant.
static func frame(body: Node3D, at: Vector2, hole: Vector2, bar: float, mat: Material) -> void:
	var z := D / 2 + 0.012
	for s in [-1, 1]:
		mesh(body, Vector3(hole.x + bar * 2, bar, 0.03), Vector3(at.x, at.y + s * (hole.y + bar) / 2, z), mat)
		mesh(body, Vector3(bar, hole.y, 0.03), Vector3(at.x + s * (hole.x + bar) / 2, at.y, z), mat)


## Enseigne au pochoir sur la face avant (texte déjà traduit, en capitales).
static func stencil(parent: Node3D, pos: Vector3, px := 28) -> Label3D:
	var l := Label3D.new()
	l.pixel_size = 0.0022
	l.font = UiKit.TEXT_FONT
	l.font_size = UiKit.size(px)
	l.outline_size = 0
	l.modulate = Color(0.85, 0.95, 0.95)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.position = pos
	parent.add_child(l)
	return l


## Rivets aux coins d'un pan de face avant (décor des graphismes hauts).
static func rivets(parent: Node3D, w: MineFloor, center: Vector2, span: Vector2) -> void:
	var group := Node3D.new()
	parent.add_child(group)
	var mat := w.material(METAL.lightened(0.15))
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			mesh(group, Vector3(0.026, 0.026, 0.014), Vector3(center.x + sx * span.x / 2, center.y + sy * span.y / 2, D / 2 + 0.006), mat)
	w.look.detail(group, 2)


static func mesh(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func box(body: Node3D, size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	body.add_child(col)
