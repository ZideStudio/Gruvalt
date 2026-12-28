class_name SurfaceForest
extends RefCounted
## Forêt du 0 (SurfaceNature), tirée après le reste, aux mêmes places dans les deux mondes : arbres épars dans le
## fond, une vraie forêt sur les pentes tout autour du cratère (derrière l'abri aussi), jusqu'à la crête et au-delà
## (plus dense en graphismes moyens et hauts), avec ses broussailles, et bien plus de pierres et de cailloux. Dans le
## cratère vert des vitres, arbres feuillus et buissons verts ; dans le vrai paysage, arbres nus et broussailles
## d'épines noires. Rien à moins de 5 m d'un abri (SurfaceShelters).

const TREES := 140  # épars dans le fond
const FOREST := [700, 800]  # sur les pentes : toujours, puis en plus dès les graphismes moyens
const BRUSH := [440, 500]  # broussailles des pentes, de même
const BAND := Vector2(-12.0, 30.0)  # des pentes : depuis un peu avant leur pied jusqu'au-delà de la crête (m)
const GROW := 70.0  # au loin, les broussailles doublent de taille tous les… (m) : on les voit encore
const STONES := 280
const PEBBLES := 3000


static func build(n: SurfaceNature) -> void:
	for k in TREES:
		if k % 20 == 0:
			await n.tick()
		var p := n.spot(10.0, 190.0, PI)
		if _clear(n, p):
			n._tree(p, false)
	var kept := [n._trunks, n._blobs, n._cones]
	for lvl in FOREST.size():
		n._trunks = []
		n._blobs = []
		n._cones = []
		await _slopes(n, FOREST[lvl], func(p: Vector3): n._tree(p, false))
		await _slopes(n, BRUSH[lvl], func(p: Vector3): _brush(n, p))
		for m in [["trunk", n._trunks], ["rock", n._blobs], ["cone", n._cones]]:  # feuillage : boules à peu de facettes
			var mmi: MultiMeshInstance3D = await n.multi(SurfaceNature._mesh(m[0]), m[1])
			if mmi and lvl > 0:
				n.w.look.detail(mmi, lvl)
	n._trunks = kept[0]
	n._blobs = kept[1]
	n._cones = kept[2]
	for k in STONES:
		if k % 100 == 0:
			await n.tick()
		n._stone(n.spot(2.5, 120.0, PI), n.rng.randf_range(0.3, 1.8))
	for k in PEBBLES:
		if k % 200 == 0:
			await n.tick()
		n._stone(n.spot(1.2, 40.0, PI), n.rng.randf_range(0.04, 0.2))


## count places sur les pentes du cratère, tout autour, chacune passée à put.
static func _slopes(n: SurfaceNature, count: int, put: Callable) -> void:
	var done := 0
	var tries := 0
	while done < count and tries < count * 8:
		tries += 1
		if tries % 40 == 0:
			await n.tick()
		var p := n.spot(30.0, SurfaceNature.EDGE - 25.0, PI)
		var d := SurfaceNature.outside(p.x, p.z)
		if d < BAND.x or d > SurfaceNature.SLOPE + BAND.y or not _clear(n, p):
			continue
		put.call(p)
		done += 1


static func _clear(n: SurfaceNature, p: Vector3) -> bool:
	return not n.shelters.any(func(q): return q.distance_to(Vector2(p.x, p.z)) < 5.0)


## Broussaille, plus grosse au loin pour se voir encore : buisson vert dans le cratère des vitres, rameaux d'épines
## nus en étoile dans le vrai paysage (mêmes tirages).
static func _brush(n: SurfaceNature, p: Vector3) -> void:
	var grow := 1.0 + (Vector2(p.x, p.z).length() - 60.0) / GROW
	var size := n.rng.randf_range(0.7, 1.5) * grow
	var tint := Color(0.2, 0.44, 0.15).lerp(Color(0.34, 0.54, 0.2), n.rng.randf())
	if n.alive:
		var s := Vector3(1.5, 0.8, 1.5) * size
		n._blobs.append([Transform3D(Basis.from_scale(s), p + Vector3.UP * s.y * 0.3), tint])
	for t in 6:
		var dir := Basis(Vector3.UP, n.rng.randf() * TAU) * Basis(Vector3.RIGHT, n.rng.randf_range(0.2, 1.2)) * Vector3.UP
		var length := n.rng.randf_range(0.5, 1.0) * size
		if n.alive:
			continue
		var twig := Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(0.06, length, 0.06) * Vector3(grow, 1, grow))
		n._trunks.append([Transform3D(twig, p + dir * length / 2.0), Color(0.05, 0.048, 0.045).lerp(Color(0.12, 0.115, 0.11), float(t) / 6.0)])
