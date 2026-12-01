class_name Garland
extends RefCounted
## Guirlandes du décor (RoomSkin, CabinSkin) : un fil tendu à hauteur y le long des quatre murs d'une pièce de
## demi-côtés half, qui pend entre ses crochets (tous les SPAN m au plus, de sag au milieu), et des objets accrochés tous
## les step m (ampoules, fanions) tournés vers l'intérieur ; un MultiMesh par matériau, plus un pour le fil.

const SPAN := 3.2
const INSET := 0.14  # écart au mur
const END := 0.6  # écart aux coins


## Pose la guirlande ; renvoie les MultiMesh des objets, un par matériau de mats (dans l'ordre).
static func hang(parent: Node3D, half: Vector2, y: float, sag: float, step: float, mesh: Mesh, mats: Array,
		wire: Material, rng: RandomNumberGenerator, inset := INSET, end := END, thick := 0.018) -> Array:
	var r := half.x
	var q := half.y
	var items := []
	for m in mats:
		items.append([])
	var wires := []
	var walls := [
		[Vector3(-r + inset, y, -q + end), Vector3(-r + inset, y, q - end)],
		[Vector3(r - inset, y, -q + end), Vector3(r - inset, y, q - end)],
		[Vector3(-r + end, y, q - inset), Vector3(r - end, y, q - inset)],
		[Vector3(-r + end, y, -q + inset), Vector3(r - end, y, -q + inset)],
	]
	var k := 0
	for wall in walls:
		var a: Vector3 = wall[0]
		var b: Vector3 = wall[1]
		var length := a.distance_to(b)
		var spans := maxi(1, ceili(length / SPAN))
		var span := length / spans
		var inward := Vector3(-signf(a.x), 0, 0) if is_equal_approx(a.x, b.x) else Vector3(0, 0, -signf(a.z))
		var yaw := atan2(inward.x, inward.z)
		var last := a
		var d := 0.0
		while d <= length + 0.001:
			var t := fmod(d, span) / span
			var p := a.lerp(b, d / length) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
			if d > 0.0:
				wires.append(_segment(last, p))
			last = p
			var tilt := Basis(Vector3.BACK, rng.randf_range(-0.15, 0.15))
			items[k % mats.size()].append(Transform3D(Basis(Vector3.UP, yaw) * tilt, p))
			k += 1
			d += step
	var out := []
	for i in mats.size():
		out.append(_multi(parent, mesh, mats[i], items[i]))
	_multi(parent, Shapes.rounded_box(Vector3(1, thick, thick)), wire, wires)
	return out


## Bout de fil de p à q (boîte unité étirée le long de x).
static func _segment(p: Vector3, q: Vector3) -> Transform3D:
	var x := q - p
	var side := x.cross(Vector3.UP).normalized()
	var up := side.cross(x.normalized())
	return Transform3D(Basis(x, up, side), (p + q) / 2)


static func _multi(parent: Node3D, mesh: Mesh, mat: Material, xf: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi
