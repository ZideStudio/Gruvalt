class_name SurfaceNature
extends RefCounted
## Paysage du 0 (Surface), construit deux fois aux mêmes places (même graine) : le cratère vert que montrent les vitres
## de la cabine (alive), et ce qu'il est vraiment : terre grise et sèche, rien que des pierres, arbres noirs brûlés
## sans feuilles. Le cratère : un grand rectangle aux coins arrondis, fond à peu près plat mais bosselé, puis des
## pentes jusqu'à sa crête ; si large qu'on n'en voit pas les côtés depuis la cabine, seulement le bord d'en face.
## L'abri de l'ascenseur est au fond, la vue de la cabine part vers +z (sa droite : -x). Trois arbres près de l'abri
## (deux à droite, un à gauche), les autres épars, plus loin, tout autour (derrière l'abri aussi). Mort : arbres nus,
## buissons d'épines noircis, rien de coloré. Forêt des pentes et pierres : SurfaceForest ; herbe : SurfaceFlora ;
## abris des autres prisonniers : SurfaceShelters ; tout cela aussi aux mêmes places dans les deux mondes.
## Tout est posé sur le maillage du terrain
## (ground), pas sur sa hauteur exacte : au loin, ses sommets s'espacent. Tout passe sur le calque Surface.OUTSIDE, le
## seul qu'éclaire le soleil de chaque monde. Les tirages communs aux deux mondes se font dans le même ordre, ce qui ne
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
const FAR_TREES := 110  # épars, plus loin, tout autour
const STONES := 120
const PEBBLES := 900
const FLOWERS := 480

static var _paint: StandardMaterial3D  # couleurs de sommet ou d'instance (sRGB), en toon

var w: MineFloor
var alive := true
var root: Node3D
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var _trunks := []  # [Transform3D, Color] par instance
var _blobs := []
var _cones := []
var _rocks := []
var trees := []  # [pied, rayon, hauteur du tronc] : collisions du dehors (SurfaceGround)
var boulders := []  # [centre, taille] des grosses pierres
var shelters: Array[Vector2] = []  # abris des autres prisonniers (SurfaceShelters)
var mesh := SurfaceGround.new()  # hauteurs des sommets du terrain
var pace: SurfacePrep  # construit par tranches (SurfacePrep.tick) ; null : d'une traite


## Construit le paysage dans parent ; renvoyé pour sa hauteur du sol (height). by : par tranches (SurfacePrep), sinon
## d'une traite (sans by, rien n'y attend : Callable.call le prend tel quel, InfoShot).
static func build(world: MineFloor, parent: Node3D, green: bool, by: SurfacePrep = null) -> SurfaceNature:
	var n := SurfaceNature.new()
	n.w = world
	n.alive = green
	n.root = parent
	n.pace = by
	n.rng.seed = SEED
	n.noise.seed = SEED
	n.noise.frequency = 0.035
	await n.mesh.build(n)
	n._trees()
	await SurfaceShelters.build(n)  # avant les arbres morts en plus : à l'écart des seuls arbres communs
	await n._scatter()
	await SurfaceFlora.build(n)
	await n.multi(_mesh("trunk"), n._trunks)
	await n.multi(_mesh("blob"), n._blobs)
	await n.multi(_mesh("cone"), n._cones)
	await n.multi(_mesh("rock"), n._rocks)
	return n


## Dans les longues boucles : au-delà du budget de l'image, la suite à la prochaine (SurfacePrep.tick).
func tick() -> void:
	if pace:
		await pace.tick()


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


## Hauteur du maillage du terrain sous (x, z) (SurfaceGround) : ce qu'on y pose ne flotte pas.
func ground(x: float, z: float) -> float:
	return mesh.at(x, z)


## Place au sol tirée entre rmin et rmax, à moins de spread (rad) de l'axe de la vue (PI : tout autour) ; jamais sur le seuil de béton
## devant la porte (repoussée juste devant), ni dans l'abri.
func spot(rmin: float, rmax: float, spread: float) -> Vector3:
	var a := rng.randf_range(-spread, spread)
	var r := rng.randf_range(rmin, rmax)
	var x := sin(a) * r
	var z := cos(a) * r
	if absf(x) < SILL.x and z < SILL.y and z > SHELTER.y:
		z = SILL.y + absf(z) * 0.5
	elif absf(x) < SHELTER.x and z < SILL.y and z > SHELTER.y:
		x = signf(x) * (SHELTER.x + 0.3)
	return Vector3(x, ground(x, z), z)


## Arbres ronds (boules de feuillage) ou sapins (cônes) ; morts, troncs noirs et branches nues. Les trois proches
## sont ronds.
func _trees() -> void:
	for spot in NEAR_TREES:
		_tree(Vector3(spot.x, ground(spot.x, spot.y), spot.y), true)
	for k in FAR_TREES:
		var p := spot(45.0, 200.0, PI)
		if not SurfaceShelters.covers(p, 3.0):
			_tree(p, false)


func _tree(p: Vector3, near: bool) -> void:
	var h := rng.randf_range(6.5, 10.5) if near else rng.randf_range(6.0, 13.0)
	var r := rng.randf_range(0.22, 0.4) * h / 7.0
	var pine := rng.randf() < 0.4 and not near
	var lean := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.08))
	var trunk_h := h * (0.92 if pine else 0.6)
	var shade := rng.randf() * 0.2  # tiré dans les deux mondes
	var bark := Color(0.36, 0.25, 0.15).darkened(shade) if alive else Color(0.05, 0.045, 0.04)
	_trunks.append([Transform3D(lean * Basis.from_scale(Vector3(r * 2.0, trunk_h, r * 2.0)), p + lean * Vector3.UP * trunk_h / 2.0), bark])
	trees.append([p, r, trunk_h])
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
		rng.randf()  # tirage des feuilles d'autrefois : les places qui suivent ne bougent pas
		if not alive:
			var basis := Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(thick * 2.0, length, thick * 2.0))
			_trunks.append([Transform3D(basis, from + dir * length / 2.0), bark])


## Buissons (morts : des épines sèches, rameaux nus en étoile), pierres, cailloux et fleurs ; le paysage mort a bien
## plus de pierres et de cailloux.
func _scatter() -> void:
	for k in 100:  # buissons, jusque devant l'ascenseur
		if k % 20 == 0:
			await tick()
		var p := spot(2.6, 45.0, PI)
		var s := Vector3(rng.randf_range(0.8, 1.9), rng.randf_range(0.6, 1.1), rng.randf_range(0.8, 1.9))
		var tint := Color(0.22, 0.48, 0.17).lerp(Color(0.36, 0.56, 0.2), rng.randf())
		var bare := SurfaceShelters.covers(p, 0.8)
		if alive and not bare:
			_blobs.append([Transform3D(Basis.from_scale(s), p + Vector3.UP * s.y * 0.3), tint])
		for t in 7:  # rameaux, tirés dans les deux mondes
			var dir := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.2, 1.3)) * Vector3.UP
			var length := rng.randf_range(0.5, 1.0) * s.y * 1.3
			if not alive and not bare:
				var twig := Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(0.05, length, 0.05))
				_trunks.append([Transform3D(twig, p + dir * length / 2.0), Color(0.05, 0.048, 0.045).lerp(Color(0.13, 0.125, 0.12), float(t) / 7.0)])
	for k in STONES:
		_stone(spot(4.0, 90.0, PI), rng.randf_range(0.25, 1.3))
	await tick()
	for k in PEBBLES:
		if k % 200 == 0:
			await tick()
		_stone(spot(1.5, 30.0, PI), rng.randf_range(0.04, 0.14))
	for k in FLOWERS:
		if k % 200 == 0:
			await tick()
		var p := spot(2.0, 32.0, PI)
		var tint: Color = [Color(0.95, 0.95, 0.9), Color(1.0, 0.85, 0.2), Color(0.75, 0.5, 0.95), Color(1.0, 0.55, 0.6)][rng.randi() % 4]
		var lift := rng.randf_range(0.2, 0.4)
		if alive and not SurfaceShelters.covers(p):
			_blobs.append([Transform3D(Basis.from_scale(Vector3.ONE * 0.09), p + Vector3.UP * lift), tint])
	await SurfaceForest.build(self)


## Pierre aplatie, tournée au hasard, enfoncée d'un tiers.
func _stone(p: Vector3, size: float) -> void:
	var s := Vector3(rng.randf_range(0.8, 1.3), rng.randf_range(0.45, 0.8), rng.randf_range(0.8, 1.3)) * size
	var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
	var grey := Color(0.55, 0.54, 0.5).darkened(rng.randf_range(0.0, 0.35))
	if SurfaceShelters.covers(p):
		return
	_rocks.append([Transform3D(b * Basis.from_scale(s), p + Vector3.UP * s.y * 0.2), grey if alive else grey.darkened(0.15)])
	if size > 0.7:
		boulders.append([p + Vector3.UP * s.y * 0.2, s])


func multi(mesh: Mesh, items: Array, mat: Material = null) -> MultiMeshInstance3D:
	if items.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for k in items.size():
		if k % 1000 == 999:
			await tick()
		mm.set_instance_transform(k, items[k][0])
		mm.set_instance_color(k, items[k][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat if mat else paint()
	_put(mmi)
	return mmi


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
	return null

