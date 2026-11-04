class_name FloorLights
extends RefCounted
## Balisage lumineux au sol d'un étage complet, cerné de noir, dans les deux modes de rendu : des croix en X
## autour de la grille (aux coins, plus une toutes les deux cellules sur chaque côté) et des ronds le long des
## murs, sauf celui du grand écran. Chaque rond éclaire le mur au-dessus de lui (projecteur sans ombre) ; hors
## alpha, un halo doux l'entoure au sol. Sur un étage de boss, notre salle a ses propres matériaux et note ses
## projecteurs dans w.rig : l'alerte du boss les colore.

const MARGIN := 0.55  # recul des croix hors de la grille
const ARM := Vector2(0.34, 0.07)  # bras d'une croix : longueur, largeur
const RIM := 0.035  # épaisseur du cerne noir
const WALL_GAP := 0.8  # distance des ronds au mur
const DISC := 0.12  # rayon d'un rond
const DISC_STEP := 3.0  # écart visé entre deux ronds
const HALO := 0.9  # rayon du halo
const CROSS_COLOR := Color(1.0, 0.82, 0.4)
const DISC_COLOR := Color(0.75, 0.9, 1.0)

static var _halo_mat: StandardMaterial3D


static func build(w: MineFloor, n: int, r: float) -> void:
	var a := n * MineFloor.CELL / 2.0 + MARGIN
	var between := floori(n / 2.0)
	var spots: Array[Vector2] = []
	for s in [-1, 1]:
		for t in [-1, 1]:
			spots.append(Vector2(s * a, t * a))
		for k in between:
			var c := (k - (between - 1) / 2.0) * 2.0 * MineFloor.CELL
			spots.append(Vector2(c, s * a))
			spots.append(Vector2(s * a, c))
	var cross_mat := w.material(CROSS_COLOR, true)
	var disc_mat := w.material(DISC_COLOR, true)
	var halo_mat := _halo_material()
	var boss := w.rival.is_empty() and Economy.is_boss(w.level_floor)
	if boss:
		cross_mat = cross_mat.duplicate()
		disc_mat = disc_mat.duplicate()
		halo_mat = halo_mat.duplicate()
		w.rig.merge({"cross": cross_mat, "disc": disc_mat, "halo": halo_mat, "spots": []})
	var arms: Array[Transform3D] = []
	for p in spots:
		for turn in [PI / 4, -PI / 4]:
			arms.append(Transform3D(Basis(Vector3.UP, turn), Vector3(p.x, 0, p.y)))
	_layer(w, _plane(ARM + Vector2.ONE * RIM * 2), arms, w.material(Color.BLACK), 0.005)
	_layer(w, _plane(ARM), arms, cross_mat, 0.009)
	# Ronds : le mur de la gaine coins compris, puis les deux murs latéraux jusqu'avant le mur de l'écran.
	var b := r - WALL_GAP
	var per_side := maxi(2, roundi(2 * b / DISC_STEP))
	var discs := []  # [position, direction du mur]
	for i in per_side + 1:
		discs.append([Vector3(lerpf(-b, b, float(i) / per_side), 0, -b), Vector3.FORWARD])
	for x in [-b, b]:
		for i in range(1, per_side):
			discs.append([Vector3(x, 0, lerpf(-b, b, float(i) / per_side)), Vector3(signf(x), 0, 0)])
	var at: Array[Transform3D] = []
	for d in discs:
		at.append(Transform3D(Basis(), d[0]))
	_layer(w, _disc(DISC + RIM), at, w.material(Color.BLACK), 0.004)
	_layer(w, _disc(DISC), at, disc_mat, 0.008)
	var halo := PlaneMesh.new()
	halo.size = Vector2.ONE * HALO * 2
	w.look.detail(_layer(w, halo, at, halo_mat, 0.003), 1)
	if not w.rival.is_empty():  # salle voisine : les marques seules, sans projecteurs
		return
	for d in discs:
		var to_wall: Vector3 = d[1]
		var spot := SpotLight3D.new()
		var aim := (to_wall * WALL_GAP + Vector3.UP * 3.0).normalized()  # vers le mur, à hauteur d'homme et au-dessus
		spot.transform = Transform3D(Basis.looking_at(aim, to_wall.cross(Vector3.UP)), d[0] + Vector3.UP * 0.05)
		spot.spot_range = 5.0
		spot.spot_angle = 32.0
		spot.light_energy = 2.0
		spot.light_color = DISC_COLOR
		spot.light_specular = 0.2
		spot.light_volumetric_fog_energy = 0.0
		w.level.add_child(spot)
		if boss:
			w.rig.spots.append(spot)


static func _plane(size: Vector2) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = size
	return p


static func _disc(radius: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = 0.002
	c.radial_segments = 20
	c.rings = 1
	return c


## Halo additif : dégradé radial de la couleur des ronds vers le transparent.
static func _halo_material() -> StandardMaterial3D:
	if _halo_mat:
		return _halo_mat
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.45))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.albedo_texture = tex
	_halo_mat.albedo_color = DISC_COLOR
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _halo_mat


## Une couche de marques posées à la hauteur y, en une seule MultiMesh.
static func _layer(w: MineFloor, mesh: Mesh, at: Array[Transform3D], mat: Material, y: float) -> MultiMeshInstance3D:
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
	w.level.add_child(mmi)
	return mmi
