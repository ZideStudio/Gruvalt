class_name SurfaceFlora
extends RefCounted
## Herbe du 0 (SurfaceNature), aux mêmes places dans les deux mondes (sa propre graine : ce que le reste a tiré n'y
## change rien) : verte dans le cratère que montrent les vitres ; dans le vrai paysage, à peine plus rare, des brins
## noirs. Tout autour de l'abri (derrière aussi) : dense près de lui, puis une seconde bande sur les pentes jusqu'à la
## crête : des touffes plus rares, de plus en plus grandes avec la distance pour se voir de loin, plus nombreuses en
## graphismes hauts (look.detail). Pas sur la terre à nu.

const GRASS := 13000  # autour de l'abri
const NEAR := 56.0  # fin de la bande dense (m)
const FAR := 260.0
const HILLS := [7000, 9000]  # pentes : toujours, puis en plus en graphismes hauts
const GROW := 45.0  # une touffe des pentes double de taille tous les… (m)
const DRY := 0.85  # part des touffes qui restent dans le vrai paysage

static var _grass: ShaderMaterial
static var _tuft: ArrayMesh


static func build(n: SurfaceNature) -> void:
	n.rng.seed = SurfaceNature.SEED + 1
	var near := []
	for k in GRASS:
		if k % 400 == 0:
			await n.tick()
		var p := n.spot(1.0, 6.0 + (NEAR - 6.0) * pow(n.rng.randf(), 1.8), PI)
		_tuft_at(n, near, p, 1.0)
	await n.multi(tuft(), near, material())
	for lvl in HILLS.size():
		var far := []
		for k in HILLS[lvl]:
			if k % 400 == 0:
				await n.tick()
			var p := n.spot(NEAR, FAR, PI)
			var keep := SurfaceNature.outside(p.x, p.z) < SurfaceNature.SLOPE + 4.0  # au-delà de la crête : jamais vu
			_tuft_at(n, far, p, 1.0 + (Vector2(p.x, p.z).length() - NEAR) / GROW, keep)
		var mmi: MultiMeshInstance3D = await n.multi(tuft(), far, material())
		if mmi:
			n.w.look.detail(mmi, lvl + 1)


## Une touffe en p (grow : agrandie au loin) ; les tirages se font même si elle ne pousse pas.
static func _tuft_at(n: SurfaceNature, into: Array, p: Vector3, grow: float, keep := true) -> void:
	var s := Vector3(1, n.rng.randf_range(0.25, 0.55), 1) * n.rng.randf_range(0.8, 1.3) * grow
	var yaw := n.rng.randf() * TAU
	var pick := n.rng.randf()
	if not keep or SurfaceShelters.covers(p) or n.noise.get_noise_2d(p.x * 1.7 + 40.0, p.z * 1.7) * 0.5 + 0.5 > 0.72:  # terre à nu
		return
	var tint := Color(0.42, 0.68, 0.24).lerp(Color(0.3, 0.52, 0.18), pick)
	if not n.alive:
		if pick > DRY:
			return
		tint = Color(0.035, 0.035, 0.035).lerp(Color(0.09, 0.088, 0.085), pick / DRY)  # brûlée : brins noirs
		s.y *= 0.8
	into.append([Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(s), p), tint])


static func material() -> ShaderMaterial:
	if _grass == null:
		var sh := Shader.new()
		sh.code = SurfaceShaders.GRASS
		_grass = ShaderMaterial.new()
		_grass.shader = sh
	return _grass


## Touffe d'herbe : quatre brins (un triangle chacun) en éventail ; le shader les éclaire comme le sol.
static func tuft() -> ArrayMesh:
	if _tuft:
		return _tuft
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k in 4:
		var yaw := Basis(Vector3.UP, k * PI / 4.0 + 0.3 * k)
		var lean := yaw * Vector3(0.25, 0, 0) * (1.0 if k % 2 == 0 else -0.6)
		for v in [Vector3(-0.035, 0, 0), Vector3(0.035, 0, 0), Vector3(0, 1, 0) + lean]:
			st.add_vertex(yaw * v if v.y == 0.0 else v)
	_tuft = st.commit()
	return _tuft
