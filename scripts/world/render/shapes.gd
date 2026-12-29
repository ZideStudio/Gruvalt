class_name Shapes
extends RefCounted
## Maillages partagés. box : pavé aux arêtes franches, normales plates, pour tout le mobilier (DA pixel-art carrée ;
## blocs et pépites passent par MineFloor.cube()). UV de 0 à 1 sur chaque face.

const STAR_DENT := 0.45  # creux d'une étoile, en part de son rayon

static var _cache := {}


static func box(size: Vector3) -> ArrayMesh:
	if _cache.has(size):
		return _cache[size]
	var h := size / 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for sgn in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var quad := []
			for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := n * h[axis]
				p[u] = q[0] * h[u]
				p[v] = q[1] * h[v]
				quad.append([p, Vector2(q[0] * 0.5 + 0.5, q[1] * 0.5 + 0.5)])
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var a: Array = quad[tri[0]]
				var b: Array = quad[tri[1]]
				var c: Array = quad[tri[2]]
				# Godot dessine les faces avant dans le sens horaire vu de l'extérieur.
				if (b[0] - a[0]).cross(c[0] - a[0]).dot(n) > 0.0:
					var swap := b
					b = c
					c = swap
				for vert in [a, b, c]:
					st.set_normal(n)
					st.set_uv(vert[1])
					st.add_vertex(vert[0])
	var mesh := st.commit()
	_cache[size] = mesh
	return mesh


## Pointe et creux d'une étoile à cinq branches de rayon r, la première pointe en haut (dir -1 : y vers le bas, écrans 2D).
static func star_points(r: float, dir := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 10:
		out.append(Vector2.from_angle(PI / 2.0 + i * PI / 5.0) * Vector2(1.0, dir) * (r if i % 2 == 0 else r * STAR_DENT))
	return out


## Étoile plate à cinq branches, face vers +z, centrée sur l'origine : rayon r, épaisseur depth. Surface 0 : les deux
## faces ; 1 : la tranche (un autre matériau la détache de la face).
static func star(r: float, depth: float) -> ArrayMesh:
	var key := "star%s/%s" % [r, depth]
	if _cache.has(key):
		return _cache[key]
	var rim := star_points(r)
	var h := Vector3(0, 0, depth / 2.0)
	var faces := SurfaceTool.new()
	var edge := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		var a := Vector3(rim[i].x, rim[i].y, 0.0)
		var b := Vector3(rim[(i + 1) % rim.size()].x, rim[(i + 1) % rim.size()].y, 0.0)
		faces.set_normal(Vector3.BACK)
		for v: Vector3 in [h, b + h, a + h]:
			faces.add_vertex(v)
		faces.set_normal(Vector3.FORWARD)
		for v: Vector3 in [-h, a - h, b - h]:
			faces.add_vertex(v)
		edge.set_normal((b - a).cross(Vector3.BACK).normalized())
		for v: Vector3 in [a + h, b + h, b - h, a + h, b - h, a - h]:
			edge.add_vertex(v)
	var mesh := edge.commit(faces.commit())
	_cache[key] = mesh
	return mesh


## Bande courbe d'axe vertical (écran incurvé) : arc de rayon radius (> 0 : creux vers +z, l'axe devant ;
## < 0 : bombé), de demi-angle half, haute de h, centrée sur l'origine ; UV de gauche à droite, de haut en bas.
static func arc_strip(radius: float, half: float, h: float, segments := 24) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a := lerpf(-half, half, float(i) / segments)
		var b := lerpf(-half, half, float(i + 1) / segments)
		var u0 := float(i) / segments
		var u1 := float(i + 1) / segments
		_quad(st, [arc_point(radius, a, h / 2), arc_point(radius, b, h / 2), arc_point(radius, b, -h / 2), arc_point(radius, a, -h / 2)],
			[Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)], [_arc_n(a), _arc_n(b), _arc_n(b), _arc_n(a)])
	return st.commit()


## Dalle courbe : la bande, épaisse de depth vers l'arrière (cadre d'un écran incurvé).
static func arc_slab(radius: float, half: float, h: float, depth: float, segments := 24) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var no_uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var back := radius + depth  # rayon de la face arrière, vue depuis l'axe
	for i in segments:
		var a := lerpf(-half, half, float(i) / segments)
		var b := lerpf(-half, half, float(i + 1) / segments)
		var fa := _arc_n(a)
		var fb := _arc_n(b)
		_quad(st, [arc_point(radius, a, h / 2), arc_point(radius, b, h / 2), arc_point(radius, b, -h / 2), arc_point(radius, a, -h / 2)], no_uv, [fa, fb, fb, fa])
		_quad(st, [arc_point(back, a, h / 2, radius), arc_point(back, b, h / 2, radius), arc_point(back, b, -h / 2, radius), arc_point(back, a, -h / 2, radius)],
			no_uv, [-fa, -fb, -fb, -fa])
		for y in [h / 2, -h / 2]:
			var n := Vector3.UP * signf(y)
			_quad(st, [arc_point(radius, a, y), arc_point(radius, b, y), arc_point(back, b, y, radius), arc_point(back, a, y, radius)], no_uv, [n, n, n, n])
	for a in [-half, half]:
		var n := Vector3(cos(a), 0, sin(a)) * signf(a)
		_quad(st, [arc_point(radius, a, h / 2), arc_point(back, a, h / 2, radius), arc_point(back, a, -h / 2, radius), arc_point(radius, a, -h / 2)], no_uv, [n, n, n, n])
	return st.commit()


## Joue bombée : segment de disque plein, épais de h, dans le repère d'une bande bombée (arc_strip, radius < 0) ; à
## facettes, sans dos (sa corde se colle contre un meuble).
static func arc_plug(radius: float, half: float, h: float, segments := 10) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var no_uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var chord := arc_point(radius, half, 0.0).z
	for i in segments:
		var a := lerpf(-half, half, float(i) / segments)
		var b := lerpf(-half, half, float(i + 1) / segments)
		var front := _arc_n((a + b) / 2.0)
		_quad(st, [arc_point(radius, a, h / 2), arc_point(radius, b, h / 2), arc_point(radius, b, -h / 2), arc_point(radius, a, -h / 2)],
			no_uv, [front, front, front, front])
		for y in [h / 2, -h / 2]:
			var n := Vector3.UP * signf(y)
			var pa := arc_point(radius, a, y)
			var pb := arc_point(radius, b, y)
			_quad(st, [pa, pb, Vector3(pb.x, y, chord), Vector3(pa.x, y, chord)], no_uv, [n, n, n, n])
	return st.commit()


## Haut de meuble arrondi, posé sur y = 0, dos en z = 0 : vus de face, ses deux coins du haut ont le rayon corner ; son arête
## de devant s'arrondit (lip) à mesure qu'elle monte dans ces coins. En bas et aux flancs, arêtes franches.
static func crown(size: Vector3, corner: float, lip: float, segments := 8) -> ArrayMesh:
	var line := [[Vector2(-size.x / 2, 0), Vector2.LEFT, 0.0]]  # contour, de gauche à droite : point, normale, arrondi de l'arête
	for s in [-1.0, 1.0]:
		for i in segments + 1:
			var k := float(i) / segments if s < 0.0 else 1.0 - float(i) / segments  # 0 : flanc, 1 : dessus
			var n := Vector2(s * cos(k * PI / 2), sin(k * PI / 2))
			line.append([Vector2(s * (size.x / 2 - corner), size.y - corner) + n * corner, n, lip * smoothstep(0.0, 1.0, k)])
	line.append([Vector2(size.x / 2, 0), Vector2.RIGHT, 0.0])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var no_uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var rounds := 4  # facettes de l'arête
	for i in line.size():
		var a: Array = line[i]
		var b: Array = line[(i + 1) % line.size()]  # le dernier referme le dessous
		var ends := [a, b]
		var rows := []  # du dos à la façade : [point, normale] à chaque bout
		for r in range(-1, rounds + 1):
			var row := []
			for e in ends:
				var n3 := Vector3(e[1].x, e[1].y, 0) if b != line[0] else Vector3.DOWN
				var t := PI / 2 * maxf(r, 0) / rounds
				var p: Vector2 = e[0] - e[1] * e[2] * (1.0 - cos(t))
				row.append([Vector3(p.x, p.y, 0.0 if r < 0 else size.z - e[2] * (1.0 - sin(t))), n3 * cos(t) + Vector3.BACK * sin(t) if e[2] > 0.0 else n3])
			rows.append(row)
		for r in rows.size() - 1:
			if r == 0 or a[2] + b[2] > 0.0:
				var q := [rows[r][0], rows[r][1], rows[r + 1][1], rows[r + 1][0]]
				_quad(st, q.map(func(v): return v[0]), no_uv, q.map(func(v): return v[1]))
		for z in [0.0, size.z]:  # dos, puis façade, en éventail
			var n3 := Vector3.BACK if z > 0.0 else Vector3.FORWARD
			var tips := ends.map(func(e: Array) -> Vector3:
				var p: Vector2 = e[0] - e[1] * (e[2] if z > 0.0 else 0.0)
				return Vector3(p.x, p.y, z))
			_quad(st, [Vector3(0, size.y / 2, z), tips[0], tips[1], tips[1]], no_uv, [n3, n3, n3, n3])
	return st.commit()


## Point de l'arc d'angle a, à la distance rho de l'axe placé en (0, ·, radius).
static func arc_point(rho: float, a: float, y: float, radius := NAN) -> Vector3:
	var axis := rho if is_nan(radius) else radius
	return Vector3(rho * sin(a), y, axis - rho * cos(a))


## Normale de la face avant (tournée vers l'axe) à l'angle a.
static func _arc_n(a: float) -> Vector3:
	return Vector3(-sin(a), 0, cos(a))


## Quadrilatère en deux triangles, tournés pour que leur face avant suive les normales (sens horaire, Godot).
static func _quad(st: SurfaceTool, p: Array, uv: Array, n: Array) -> void:
	for tri in [[0, 1, 2], [0, 2, 3]]:
		var order: Array = tri
		if (p[tri[1]] - p[tri[0]]).cross(p[tri[2]] - p[tri[0]]).dot(n[tri[0]] + n[tri[1]] + n[tri[2]]) > 0.0:
			order = [tri[0], tri[2], tri[1]]
		for k in order:
			st.set_normal(n[k])
			st.set_uv(uv[k])
			st.add_vertex(p[k])
