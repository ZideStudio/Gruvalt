class_name Carpet
extends RefCounted
## Tapis d'honneur, de la porte palière jusqu'aux croix de la grille, au premier étage de chaque phase : rouge à
## celui de la phase en cours, bleu à ceux des phases passées (le -13 en phase 2, le -23 et le -13 en phase 3) ; noir et
## rouge à un étage de boss (galon, losanges et franges rouges).
## À peine surélevé et sans gêne : seules les pépites s'y posent (calque LAYER), joueur et Roombots le traversent.

const LAYER := 32  # calque du tapis, dans le masque des pépites seulement
const WIDTH := 1.7
const THICK := 0.016  # épaisseur du fond, sa bande sombre
const PILE := 0.006  # épaisseur du panneau clair posé dessus
const BORDER := 0.12  # bande sombre autour du panneau
const PIPING := Vector2(0.06, 0.04)  # galon doré : retrait depuis le bord du panneau, largeur
const MOTIF := 1.7  # écart entre deux losanges
const GAP := 0.5  # recul avant les croix
const COLORS := [Color(0.6, 0.06, 0.08), Color(0.08, 0.19, 0.55), Color(0.035, 0.03, 0.03)]  # phase en cours, phases passées, boss
const BOSS_RED := Color(0.62, 0.05, 0.06)  # bande, galon, losanges et franges du tapis d'un boss
const GOLD := Color(0.92, 0.7, 0.26)
const FRINGE := Color(0.93, 0.85, 0.64)


## Tapis de l'étage f selon les réglages en vigueur (Economy.within compris) : 0 aucun, 1 rouge, 2 bleu, 3 noir et rouge (boss).
static func kind(f: int) -> int:
	for p in range(Economy.phase, 0, -1):
		var at: Dictionary = Economy.base if p == 1 else Economy.base.get("phases", {}).get(str(p), {})
		if at.has("floor_min") and f == int(at.floor_min):
			return 1 if p == Economy.phase else 2
	return 3 if Economy.is_boss(f) else 0


## Pose le tapis de l'étage f s'il en a un : de la porte palière (mur en z = -r) aux croix du carré de côté marks ;
## tint : une autre couleur (AnomalyEvent). Renvoie sa racine (« Carpet »), ou null.
static func build(w: MineFloor, f: int, marks: int, r: float, tint: Variant = null) -> Node3D:
	var k := kind(f)
	var start := -r + 0.16
	var end := -(marks * MineFloor.CELL / 2.0 + FloorLights.MARGIN) - GAP
	if k == 0 or end - start < 2.0:
		return null
	var length := end - start
	var root := Node3D.new()
	root.name = "Carpet"
	root.position = Vector3(0, 0, (start + end) / 2)  # droit, dans l'axe de la porte
	w.level.add_child(root)
	var c: Color = COLORS[k - 1] if tint == null else tint
	var boss := k == 3
	var gold := w.material(BOSS_RED if boss else GOLD)
	var panel := w.surface("carpet", c)
	_slab(root, Vector3(WIDTH, THICK, length), THICK / 2, w.surface("carpet", BOSS_RED.darkened(0.25) if boss else c.darkened(0.4)))
	var inner := Vector2(WIDTH - BORDER * 2, length - BORDER * 2)
	_slab(root, Vector3(inner.x, PILE + 0.002, inner.y), THICK + PILE / 2 - 0.001, panel)
	# Galon doré qui cadre le panneau.
	var top := THICK + PILE
	var frame := inner - Vector2.ONE * PIPING.x * 2
	for s in [-1, 1]:
		_slab(root, Vector3(PIPING.y, 0.006, frame.y), top, gold, Vector3(s * frame.x / 2, 0, 0))
		_slab(root, Vector3(frame.x, 0.006, PIPING.y), top, gold, Vector3(0, 0, s * frame.y / 2))
	# Losanges au milieu : or, panneau, or, l'un sur l'autre.
	var count := maxi(floori((frame.y - 0.8) / MOTIF) + 1, 1)
	var spots: Array[Transform3D] = []
	for i in count:
		spots.append(Transform3D(Basis(Vector3.UP, PI / 4), Vector3(0, 0, (i - (count - 1) / 2.0) * MOTIF)))
	_many(root, _plane(0.42), spots, gold, top + 0.002)
	_many(root, _plane(0.3), spots, panel, top + 0.004)
	_many(root, _plane(0.13), spots, gold, top + 0.006)
	_fringes(w, root, length, BOSS_RED if boss else FRINGE)
	# Seules les pépites s'y posent : ni le joueur ni les Roombots n'ont ce calque dans leur masque.
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(WIDTH, top, length)
	col.shape = sh
	col.position.y = top / 2
	body.add_child(col)
	root.add_child(body)
	return root


## Franges aux deux bouts, brins un peu de travers.
static func _fringes(w: MineFloor, root: Node3D, length: float, tone: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var at: Array[Transform3D] = []
	var n := floori((WIDTH - 0.06) / 0.05)
	for s in [-1, 1]:
		for i in n:
			var x := (i - (n - 1) / 2.0) * 0.05
			var turn := rng.randf_range(-0.12, 0.12)
			at.append(Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0, s * (length / 2 + 0.045 + rng.randf_range(-0.01, 0.01)))))
	var strands := _many(root, Shapes.rounded_box(Vector3(0.022, 0.006, 0.11)), at, w.material(tone), 0.004)
	w.look.detail(strands, 2)


## Pavé arrondi sans collision ni ombre, centré en hauteur sur y.
static func _slab(root: Node3D, size: Vector3, y: float, mat: Material, at := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rounded_box(size)
	mi.material_override = mat
	mi.position = at + Vector3.UP * y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _plane(side: float) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = Vector2.ONE * side
	return p


## Plusieurs copies d'un maillage à la hauteur y, en une seule MultiMesh.
static func _many(root: Node3D, mesh: Mesh, at: Array[Transform3D], mat: Material, y: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i].translated(Vector3.UP * y))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	return mmi
