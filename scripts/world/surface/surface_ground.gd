class_name SurfaceGround
extends RefCounted
## Sol du dehors au 0 (SurfaceNature) : son maillage en anneaux (build), sa hauteur interpolée dans ses triangles (at),
## et les collisions qu'il faut pour y marcher (solid) : le joueur sort quand les portes s'ouvrent en grand (Fuses).

const SEG := SurfaceNature.SEGMENTS

static var _radii := PackedFloat32Array()

var h := PackedFloat32Array()  # hauteur de chaque sommet : le centre, puis anneau par anneau
var faces := PackedVector3Array()  # triangles du sol en deçà de la crête, sauf autour de la gaine (solid)


## Rayons des anneaux du terrain : le centre (0), puis de NEAR à EDGE, de plus en plus espacés.
static func rings() -> PackedFloat32Array:
	if _radii.is_empty():
		_radii.append(0.0)
		for k in SurfaceNature.RINGS:
			_radii.append(SurfaceNature.NEAR * pow(SurfaceNature.EDGE / SurfaceNature.NEAR, float(k) / (SurfaceNature.RINGS - 1)))
	return _radii


## Hauteur du maillage du terrain, interpolée dans son triangle : au loin, entre deux sommets espacés de 10 à 16 m, il
## passe jusqu'à des mètres sous la hauteur exacte (SurfaceNature.height) ; ce qu'on y pose ne flotte pas.
func at(x: float, z: float) -> float:
	var rs := rings()
	var i := clampi(rs.bsearch(Vector2(x, z).length()) - 1, 0, rs.size() - 2)  # anneau intérieur
	var s := int(fposmod(atan2(x, z), TAU) / (TAU / SEG)) % SEG
	var s1 := (s + 1) % SEG
	var p := Vector2(x, z)
	if i == 0:
		return _lerp3(p, _vertex(0, 0), _vertex(1, s1), _vertex(1, s))
	var a := _vertex(i, s)
	var c := _vertex(i + 1, s1)
	var b := _vertex(i + 1, s)
	var t := _bary(p, a, c, b)
	if minf(t.x, minf(t.y, t.z)) < -0.0001:  # l'autre moitié du quadrilatère
		b = _vertex(i, s1)
		t = _bary(p, a, b, c)
		return a.y * t.x + b.y * t.y + c.y * t.z
	return a.y * t.x + c.y * t.y + b.y * t.z


## Sommet (anneau, segment) du terrain, à sa hauteur.
func _vertex(ring: int, seg: int) -> Vector3:
	if ring == 0:
		return Vector3(0, h[0], 0)
	var a := TAU * seg / SEG
	var r := rings()[ring]
	return Vector3(sin(a) * r, h[1 + (ring - 1) * SEG + seg], cos(a) * r)


func _lerp3(p: Vector2, a: Vector3, b: Vector3, c: Vector3) -> float:
	var t := _bary(p, a, b, c)
	return a.y * t.x + b.y * t.y + c.y * t.z


## Coordonnées barycentriques de p (x, z) dans le triangle a, b, c.
static func _bary(p: Vector2, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var v0 := Vector2(b.x - a.x, b.z - a.z)
	var v1 := Vector2(c.x - a.x, c.z - a.z)
	var v2 := p - Vector2(a.x, a.z)
	var den := v0.x * v1.y - v1.x * v0.y
	if is_zero_approx(den):
		return Vector3(1, 0, 0)
	var u := (v2.x * v1.y - v1.x * v2.y) / den
	var v := (v0.x * v2.y - v2.x * v0.y) / den
	return Vector3(1.0 - u - v, u, v)


## Terrain en anneaux autour de l'abri (fin de près, large au loin), normales tirées de la pente ; troué à l'aplomb de
## la gaine : la cabine qui monte n'y traverse pas le sol. Ses triangles en deçà de la crête servent aussi au sol qu'on
## foule (faces), sauf près de la gaine (la cabine y passe).
func build(n: SurfaceNature) -> void:
	await n.tick()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := PackedVector2Array()  # (x, z) de chaque sommet
	var radii := rings()
	for r in radii.size():
		if r % 6 == 5:
			await n.tick()
		for s in (1 if r == 0 else SEG):
			var a := TAU * s / SEG
			var x: float = sin(a) * radii[r]
			var z: float = cos(a) * radii[r]
			var e := 0.4
			st.set_normal(Vector3(n.height(x - e, z) - n.height(x + e, z), 2.0 * e, n.height(x, z - e) - n.height(x, z + e)).normalized())
			st.set_color(_color(n, x, z))
			h.append(n.height(x, z))
			st.add_vertex(Vector3(x, h[h.size() - 1], z))
			at.append(Vector2(x, z))
	var tris := []  # sens horaire vu d'en haut : faces tournées vers le ciel
	for s in SEG:
		tris.append([0, 1 + (s + 1) % SEG, 1 + s])
	for r in range(1, radii.size() - 1):
		var a0 := 1 + (r - 1) * SEG
		var a1 := a0 + SEG
		for s in SEG:
			var s1 := (s + 1) % SEG
			tris.append([a0 + s, a1 + s1, a1 + s])
			tris.append([a0 + s, a0 + s1, a1 + s1])
	var shaft := Rect2(-Elevator.SHAFT_X - 0.25, Elevator.CABIN_Z - Elevator.HALF.z - 0.3, Elevator.SHAFT_X * 2 + 0.5, -(Elevator.CABIN_Z - Elevator.HALF.z - 0.3))
	var keep := shaft.grow_individual(0.6, 1.0, 0.6, -0.05)  # sol qu'on foule : rien sur la gaine, des dalles devant la porte
	await n.tick()
	var count := 0
	for t in tris:
		count += 1
		if count % 1500 == 0:
			await n.tick()
		var mid: Vector2 = (at[t[0]] + at[t[1]] + at[t[2]]) / 3.0
		if shaft.has_point(mid):
			continue
		for i in t:
			st.add_index(i)
		if n.alive or SurfaceNature.outside(mid.x, mid.y) > SurfaceNature.SLOPE + RIM_PAST + 20.0 \
				or keep.has_point(at[t[0]]) or keep.has_point(at[t[1]]) or keep.has_point(at[t[2]]):
			continue
		for i in t:
			faces.append(Vector3(at[i].x, h[i], at[i].y))
	await n.tick()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = SurfaceNature.paint()
	n._put(mi)


## Couleur du sol : herbe et terre dans le cratère vert ; cendre grise et crevasses dans le vrai paysage.
static func _color(n: SurfaceNature, x: float, z: float) -> Color:
	var k := n.noise.get_noise_2d(x * 1.7 + 40.0, z * 1.7) * 0.5 + 0.5
	var d := SurfaceNature.outside(x, z)
	if n.alive:
		var c := Color(0.38, 0.6, 0.22).lerp(Color(0.24, 0.45, 0.16), k)
		if k > 0.72:  # terre à nu
			c = c.lerp(Color(0.48, 0.38, 0.25), 0.65)
		return c.lerp(Color(0.46, 0.64, 0.3), smoothstep(SurfaceNature.SLOPE * 0.3, SurfaceNature.SLOPE, d) * 0.5)
	var g := Color(0.43, 0.42, 0.4).lerp(Color(0.3, 0.29, 0.28), k)
	return g.darkened(0.3) if k > 0.7 else g  # cendre, crevasses


## Collisions du dehors, dans le repère du 0 (parent) : une seule forme, le sol tel qu'on le voit (ses triangles en
## deçà de la crête) et un pavé à chaque tronc et à chaque grosse pierre (en triangles aussi : des milliers de formes
## à part figeraient l'arrivée) ; un mur invisible juste au-delà de la crête, tout autour : on peut grimper les pentes,
## pas les passer (la mort vient bien avant). Rien sur la gaine (la cabine y passe).
const RIM_PAST := 2.0  # murs : au-delà de la crête de… (m)
const ARC := 8  # pans de mur par coin du cratère
const WALL_H := 70.0


## Forme du sol qu'on foule (préparée d'avance : SurfacePrep), par tranches.
static func shape(n: SurfaceNature, by: SurfacePrep = null) -> ConcavePolygonShape3D:
	n.pace = by
	var faces := n.mesh.faces.duplicate()
	var reach := SurfaceNature.SLOPE + RIM_PAST + 2.0
	var count := 0
	for t in n.trees:
		count += 1
		if count % 300 == 0:
			await n.tick()
		var p: Vector3 = t[0]
		if SurfaceNature.outside(p.x, p.z) < reach:
			_cuboid(faces, Vector3(t[1] * 1.6, t[2], t[1] * 1.6), p + Vector3.UP * t[2] / 2.0)
	for b in n.boulders:
		var p: Vector3 = b[0]
		if SurfaceNature.outside(p.x, p.z) < reach:
			_cuboid(faces, b[1] * 0.8, p)
	await n.tick()
	var ground := ConcavePolygonShape3D.new()
	ground.set_faces(faces)
	ground.backface_collision = true
	return ground


static func solid(parent: Node3D, ground: ConcavePolygonShape3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)
	var col := CollisionShape3D.new()
	col.shape = ground
	body.add_child(col)
	_rim(body)
	return body


## Pavé droit de taille size centré en c, en 12 triangles ajoutés à faces.
static func _cuboid(faces: PackedVector3Array, size: Vector3, c: Vector3) -> void:
	var e := size / 2.0
	var v := []
	for k in 8:
		v.append(c + Vector3(e.x if k & 1 else -e.x, e.y if k & 2 else -e.y, e.z if k & 4 else -e.z))
	for q in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		faces.append_array([v[q[0]], v[q[1]], v[q[2]], v[q[0]], v[q[2]], v[q[3]]])


## Murs invisibles le long de la crête (rectangle aux coins arrondis, un peu au-delà) : pans droits entre les coins.
static func _rim(body: StaticBody3D) -> void:
	var half := SurfaceNature.BASIN - Vector2.ONE * SurfaceNature.CORNER  # centres des coins (depuis CENTER)
	var r := SurfaceNature.CORNER + SurfaceNature.SLOPE + RIM_PAST
	var pts := PackedVector2Array()
	for c in 4:  # (+x, +z), (-x, +z), (-x, -z), (+x, -z)
		var o := SurfaceNature.CENTER + half * Vector2(1.0 if c in [0, 3] else -1.0, 1.0 if c < 2 else -1.0)
		for k in ARC + 1:
			var a := (c + float(k) / ARC) * PI / 2.0
			pts.append(o + Vector2(cos(a), sin(a)) * r)
	for k in pts.size():
		var a := pts[k]
		var b := pts[(k + 1) % pts.size()]
		var mid := (a + b) / 2.0
		var d := b - a
		if d.length() < 0.01:
			continue
		_box(body, Vector3(1.0, WALL_H, d.length() + 1.0), Vector3(mid.x, SurfaceNature.RIM_H, mid.y), Basis(Vector3.UP, atan2(d.x, d.y)))


static func _box(body: StaticBody3D, size: Vector3, at: Vector3, basis: Basis) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = Transform3D(basis, at)
	body.add_child(col)
