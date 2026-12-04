class_name Shapes
extends RefCounted
## Maillages partagés. box : pavé aux arêtes franches, normales plates, pour tout le mobilier (DA pixel-art carrée ;
## blocs et pépites passent par MineFloor.cube()). UV de 0 à 1 sur chaque face.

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
