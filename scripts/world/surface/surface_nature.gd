class_name SurfaceNature
extends RefCounted
## Paysage du 0 (Surface), construit deux fois aux mêmes places (même graine) : le cratère vert que montrent les vitres
## de la cabine (alive), et ce qu'il est vraiment : terre grise et sèche, rien que des pierres, arbres noirs brûlés
## sans feuilles. Le cratère : un grand rectangle aux coins arrondis, fond à peu près plat mais bosselé, puis des
## pentes jusqu'à sa crête ; si large qu'on n'en voit pas les côtés depuis la cabine, seulement le bord d'en face.
## L'abri de l'ascenseur est au fond, la vue de la cabine part vers +z (sa droite : -x). Trois arbres près de l'abri
## (deux à droite, un à gauche), les autres épars, plus loin : on sortira dehors en phase 2. Tout passe sur le calque Surface.OUTSIDE, le seul
## qu'éclaire le soleil de chaque monde. Les tirages communs aux deux mondes se font dans le même ordre, ce qui ne
## sert qu'à l'un est tiré quand même : les places restent les mêmes.

const SEED := 2077
const CENTER := Vector2(0, 30)  # centre du fond (x, z), devant l'abri
const BASIN := Vector2(250, 70)  # demi-côtés du fond, à peu près plat
const CORNER := 70.0  # rayon des coins arrondis
const SLOPE := 55.0  # largeur des pentes, jusqu'à la crête
const RIM_H := 28.0
const EDGE := 380.0  # bord du terrain
const RINGS := 72
const SEGMENTS := 120
const NEAR := 1.2  # premier anneau autour de l'abri
const SHELTER := Vector3(2.2, -3.9, 1.7)  # abri : demi-largeur, fond et avant (z) ; le sol y est plat
const SILL := Vector2(1.9, 2.1)  # seuil de l'abri (demi-largeur, avant) : rien n'y pousse
## Les trois arbres près de l'abri (x, z) : deux à droite, un à gauche.
const NEAR_TREES := [Vector2(-8.5, 13.0), Vector2(-15.0, 24.0), Vector2(12.0, 18.0)]
const FAR_TREES := 55  # épars, plus loin
const STONES := 60
const PEBBLES := 500
const FLOWERS := 260
const GRASS := 9000
const DEAD_STONES := 170  # le vrai paysage : bien plus de pierres
const DEAD_PEBBLES := 1300

static var _paint: StandardMaterial3D  # couleurs de sommet ou d'instance (sRGB), en toon
static var _grass: ShaderMaterial

var w: MineFloor
var alive := true
var root: Node3D
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var _trunks := []  # [Transform3D, Color] par instance
var _blobs := []
var _cones := []
var _rocks := []


## Construit le paysage dans parent ; renvoyé pour sa hauteur du sol (height).
static func build(world: MineFloor, parent: Node3D, green: bool) -> SurfaceNature:
	var n := SurfaceNature.new()
	n.w = world
	n.alive = green
	n.root = parent
	n.rng.seed = SEED
	n.noise.seed = SEED
	n.noise.frequency = 0.035
	n._terrain()
	n._trees()
	n._scatter()
	if green:
		n._meadow()
	n._multi(_mesh("trunk"), n._trunks)
	n._multi(_mesh("blob"), n._blobs)
	n._multi(_mesh("cone"), n._cones)
	n._multi(_mesh("rock"), n._rocks)
	return n


## Distance au fond du cratère (rectangle aux coins arrondis) : négative dedans, la largeur des pentes à la crête.
static func outside(x: float, z: float) -> float:
	var q := (Vector2(x, z) - CENTER).abs() - (BASIN - Vector2.ONE * CORNER)
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - CORNER


## Hauteur du sol : bosses du fond, pentes du cratère, crête cabossée ; plat autour de l'abri, à peine sous son seuil.
func height(x: float, z: float) -> float:
	var d := outside(x, z)
	var rise := smoothstep(0.0, SLOPE, d)
	var h := pow(rise, 1.7) * RIM_H if d <= SLOPE else RIM_H - (d - SLOPE) * 0.2
	h += noise.get_noise_2d(x, z) * (0.45 + rise * 5.0) + noise.get_noise_2d(x * 3.1, z * 3.1) * 0.12
	var dx := maxf(absf(x) - SHELTER.x, 0.0)
	var dz := maxf(maxf(z - SHELTER.z, SHELTER.y - z), 0.0)
	return lerpf(-0.04, h, smoothstep(0.5, 5.0, Vector2(dx, dz).length()))


func _ground(x: float, z: float) -> Color:
	var n := noise.get_noise_2d(x * 1.7 + 40.0, z * 1.7) * 0.5 + 0.5
	var d := outside(x, z)
	if alive:
		var c := Color(0.38, 0.6, 0.22).lerp(Color(0.24, 0.45, 0.16), n)
		if n > 0.72:  # terre à nu
			c = c.lerp(Color(0.48, 0.38, 0.25), 0.65)
		return c.lerp(Color(0.46, 0.64, 0.3), smoothstep(SLOPE * 0.3, SLOPE, d) * 0.5)
	var g := Color(0.43, 0.42, 0.4).lerp(Color(0.3, 0.29, 0.28), n)
	return g.darkened(0.3) if n > 0.7 else g  # cendre, crevasses


## Terrain en anneaux autour de l'abri (fin de près, large au loin), normales tirées de la pente ; troué à l'aplomb de
## la gaine : la cabine qui monte n'y traverse pas le sol.
func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := PackedVector2Array()  # (x, z) de chaque sommet
	var radii := [0.0]
	for k in RINGS:
		radii.append(NEAR * pow(EDGE / NEAR, float(k) / (RINGS - 1)))
	for r in radii.size():
		for s in (1 if r == 0 else SEGMENTS):
			var a := TAU * s / SEGMENTS
			var x: float = sin(a) * radii[r]
			var z: float = cos(a) * radii[r]
			var e := 0.4
			st.set_normal(Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized())
			st.set_color(_ground(x, z))
			st.add_vertex(Vector3(x, height(x, z), z))
			at.append(Vector2(x, z))
	var tris := []  # sens horaire vu d'en haut : faces tournées vers le ciel
	for s in SEGMENTS:
		tris.append([0, 1 + (s + 1) % SEGMENTS, 1 + s])
	for r in range(1, radii.size() - 1):
		var a0 := 1 + (r - 1) * SEGMENTS
		var a1 := a0 + SEGMENTS
		for s in SEGMENTS:
			var s1 := (s + 1) % SEGMENTS
			tris.append([a0 + s, a1 + s1, a1 + s])
			tris.append([a0 + s, a0 + s1, a1 + s1])
	var shaft := Rect2(-Elevator.SHAFT_X - 0.25, Elevator.CABIN_Z - Elevator.HALF.z - 0.3, Elevator.SHAFT_X * 2 + 0.5, -(Elevator.CABIN_Z - Elevator.HALF.z - 0.3))
	for t in tris:
		if not shaft.has_point((at[t[0]] + at[t[1]] + at[t[2]]) / 3.0):
			for i in t:
				st.add_index(i)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = paint()
	_put(mi)


## Place au sol tirée entre rmin et rmax, à moins de spread (rad) de l'axe de la vue ; jamais sur le seuil de béton
## devant la porte (repoussée juste devant), ni dans l'abri.
func _spot(rmin: float, rmax: float, spread: float) -> Vector3:
	var a := rng.randf_range(-spread, spread)
	var r := rng.randf_range(rmin, rmax)
	var x := sin(a) * r
	var z := cos(a) * r
	if absf(x) < SILL.x and z < SILL.y and z > SHELTER.y:
		z = SILL.y + absf(z) * 0.5
	elif absf(x) < SHELTER.x and z < SILL.y and z > SHELTER.y:
		x = signf(x) * (SHELTER.x + 0.3)
	return Vector3(x, height(x, z), z)


## Arbres ronds (boules de feuillage) ou sapins (cônes) ; morts, troncs noirs et branches nues. Les trois proches
## sont ronds.
func _trees() -> void:
	for spot in NEAR_TREES:
		_tree(Vector3(spot.x, height(spot.x, spot.y), spot.y), true)
	for k in FAR_TREES:
		_tree(_spot(45.0, 200.0, 1.45), false)


func _tree(p: Vector3, near: bool) -> void:
	var h := rng.randf_range(6.5, 10.5) if near else rng.randf_range(6.0, 13.0)
	var r := rng.randf_range(0.22, 0.4) * h / 7.0
	var pine := rng.randf() < 0.4 and not near
	var lean := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.08))
	var trunk_h := h * (0.92 if pine else 0.6)
	var shade := rng.randf() * 0.2  # tiré dans les deux mondes
	var bark := Color(0.36, 0.25, 0.15).darkened(shade) if alive else Color(0.05, 0.045, 0.04)
	_trunks.append([Transform3D(lean * Basis.from_scale(Vector3(r * 2.0, trunk_h, r * 2.0)), p + lean * Vector3.UP * trunk_h / 2.0), bark])
	var top := p + lean * Vector3.UP * trunk_h
	for b in 5:  # feuillage
		var tint := Color(0.2, 0.46, 0.15).lerp(Color(0.42, 0.62, 0.2), rng.randf()).darkened(rng.randf() * 0.15)
		var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.6), rng.randf_range(-1, 1)) * h * 0.13
		var size := rng.randf_range(0.28, 0.42) * h
		if not alive:
			continue
		if pine and b < 3:
			var y := h * (0.3 + b * 0.22)
			var cone := Vector3(1.0 - b * 0.25, 0.42, 1.0 - b * 0.25) * h * Vector3(0.55, 1.0, 0.55)
			_cones.append([Transform3D(lean * Basis.from_scale(cone), p + lean * Vector3.UP * (y + cone.y / 2.0)), tint.darkened(0.25)])
		elif not pine:
			_blobs.append([Transform3D(Basis.from_scale(Vector3.ONE * size), top + off), tint])
	for b in 5:  # branches, visibles sur l'arbre mort seulement
		var from := p + lean * Vector3.UP * trunk_h * rng.randf_range(0.5, 0.97)
		var dir := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.5, 1.15)) * Vector3.UP
		var length := rng.randf_range(0.18, 0.4) * h
		var thick := r * rng.randf_range(0.25, 0.45)
		if not alive:
			var basis := Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(thick * 2.0, length, thick * 2.0))
			_trunks.append([Transform3D(basis, from + dir * length / 2.0), bark])


## Buissons, pierres, cailloux et fleurs ; le paysage mort n'a que les pierres et les cailloux, en bien plus grand
## nombre.
func _scatter() -> void:
	for k in 55:  # buissons, jusque devant l'ascenseur
		var p := _spot(2.6, 45.0, 1.4)
		var s := Vector3(rng.randf_range(0.8, 1.9), rng.randf_range(0.6, 1.1), rng.randf_range(0.8, 1.9))
		var tint := Color(0.22, 0.48, 0.17).lerp(Color(0.36, 0.56, 0.2), rng.randf())
		if alive:
			_blobs.append([Transform3D(Basis.from_scale(s), p + Vector3.UP * s.y * 0.3), tint])
	for k in STONES:
		_stone(_spot(4.0, 90.0, 1.6), rng.randf_range(0.25, 1.3))
	for k in PEBBLES:
		_stone(_spot(1.5, 30.0, 1.5), rng.randf_range(0.04, 0.14))
	for k in FLOWERS:
		var p := _spot(2.0, 32.0, 1.4)
		var tint: Color = [Color(0.95, 0.95, 0.9), Color(1.0, 0.85, 0.2), Color(0.75, 0.5, 0.95), Color(1.0, 0.55, 0.6)][rng.randi() % 4]
		var lift := rng.randf_range(0.2, 0.4)
		if alive:
			_blobs.append([Transform3D(Basis.from_scale(Vector3.ONE * 0.09), p + Vector3.UP * lift), tint])
	if alive:
		return
	for k in DEAD_STONES:
		_stone(_spot(2.5, 120.0, PI), rng.randf_range(0.3, 1.8))
	for k in DEAD_PEBBLES:
		_stone(_spot(1.2, 40.0, 1.7), rng.randf_range(0.04, 0.2))


## Pierre aplatie, tournée au hasard, enfoncée d'un tiers.
func _stone(p: Vector3, size: float) -> void:
	var s := Vector3(rng.randf_range(0.8, 1.3), rng.randf_range(0.45, 0.8), rng.randf_range(0.8, 1.3)) * size
	var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
	var grey := Color(0.55, 0.54, 0.5).darkened(rng.randf_range(0.0, 0.35))
	_rocks.append([Transform3D(b * Basis.from_scale(s), p + Vector3.UP * s.y * 0.2), grey if alive else grey.darkened(0.15)])


## Herbe en touffes, dense devant l'abri, plus rare au loin ; pas sur la terre à nu.
func _meadow() -> void:
	var at := []
	for k in GRASS:
		var p := _spot(1.0, 6.0 + 50.0 * pow(rng.randf(), 1.8), 1.5)
		if noise.get_noise_2d(p.x * 1.7 + 40.0, p.z * 1.7) * 0.5 + 0.5 > 0.72:
			continue
		var s := Vector3(1, rng.randf_range(0.25, 0.55), 1) * rng.randf_range(0.8, 1.3)
		var tint := Color(0.42, 0.68, 0.24).lerp(Color(0.3, 0.52, 0.18), rng.randf())
		at.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(s), p), tint])
	if _grass == null:
		var sh := Shader.new()
		sh.code = SurfaceShaders.GRASS
		_grass = ShaderMaterial.new()
		_grass.shader = sh
	_multi(_mesh("tuft"), at, _grass)


func _multi(mesh: Mesh, items: Array, mat: Material = null) -> void:
	if items.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for k in items.size():
		mm.set_instance_transform(k, items[k][0])
		mm.set_instance_color(k, items[k][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat if mat else paint()
	_put(mmi)


func _put(v: VisualInstance3D) -> void:
	v.layers = Surface.OUTSIDE
	root.add_child(v)


## Aplat coloré par sommet ou par instance, ombrage toon (comme les pépites des blocs).
static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		CelShading.toon(_paint)
	return _paint


## Maillages de base, à facettes (style des pépites) : mis à l'échelle par instance.
static func _mesh(kind: String) -> Mesh:
	match kind:
		"trunk":
			var c := CylinderMesh.new()
			c.top_radius = 0.32
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 7
			c.rings = 1
			return c
		"cone":
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 8
			c.rings = 1
			return c
		"blob", "rock":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 9 if kind == "blob" else 6
			s.rings = 5 if kind == "blob" else 3
			return s
	return _tuft()


## Touffe d'herbe : quatre brins (un triangle chacun) en éventail, normales vers le ciel (éclairée d'un bloc).
static func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k in 4:
		var yaw := Basis(Vector3.UP, k * PI / 4.0 + 0.3 * k)
		var lean := yaw * Vector3(0.25, 0, 0) * (1.0 if k % 2 == 0 else -0.6)
		for v in [Vector3(-0.035, 0, 0), Vector3(0.035, 0, 0), Vector3(0, 1, 0) + lean]:
			st.add_vertex(yaw * v if v.y == 0.0 else v)
	return st.commit()
