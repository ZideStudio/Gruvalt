class_name Murals
extends RefCounted
## Peintures des salles saisonnières (RoomSkin) : motifs pixel-art (MuralArt) peints sur les murs, comme le numéro
## d'étage (FloorNumber) : maillage plat décollé du mur, surface « paint » (le béton du mur, teinté) ; un pixel de motif
## vaut deux pixels du béton. Les pixels qui luisent prennent un matériau émissif à eux (RoomSkin.glow : éteint avec la
## salle). Emplacements : la bande haute des murs latéraux, au-dessus des fenêtres, de part et d'autre du milieu
## (collecteur, borne) ; les coins du mur du fond, à côté du grand écran ; les coins hauts du mur de la gaine, loin du
## numéro. Tirage stable par étage, légèrement de travers.

const PX := 0.125  # côté d'un pixel de motif (m)
const OPACITY := 0.85  # peinture fraîche : bien plus franche que le numéro d'étage
const LIFT := 0.006
const ROWS := [5.0, 7.2]  # hauteurs des motifs des murs latéraux, en quinconce

static var _meshes := {}  # motif (et miroir) -> [ArrayMesh, caractères de ses surfaces]


## Peint des motifs de la liste names (au hasard de rng) sur les emplacements libres de la salle de demi-côté r.
static func paint(w: MineFloor, parent: Node3D, r: float, names: Array, rng: RandomNumberGenerator) -> void:
	for s in spots(r):
		put(w, parent, names[rng.randi() % names.size()], s[0], s[1], rng.randf_range(0.02, 0.1) * (1 if rng.randf() < 0.5 else -1))


## Emplacements [centre sur le mur, lacet du motif] d'une salle de demi-côté r.
static func spots(r: float) -> Array:
	var out := []
	var row := 0
	for side in [-1, 1]:  # murs latéraux, le motif tourné vers la salle
		var z := 4.5
		while z < r - 2.5:
			for sz in [-1, 1]:
				out.append([Vector3(side * r, ROWS[row % 2], sz * z), -side * PI / 2])
			row += 1
			z += 5.2
	var board := Board.fit(r).x / 2
	if r - board > 3.5:  # mur du fond, de part et d'autre du grand écran
		for sx in [-1, 1]:
			out.append([Vector3(sx * (board + r) / 2, 6.0, r), PI])
	if r > 15.0:  # coins hauts du mur de la gaine
		for sx in [-1, 1]:
			out.append([Vector3(sx * (r - 3.0), 7.0, -r), 0.0])
	return out


## Un motif centré en at (sur la face du mur), tourné de yaw, penché de roll ; mirror : retourné ; px : côté d'un pixel ;
## mat : matériau de chaque couleur (Callable(couleur, luit) : autocollants de la cabine, CabinSkin), sinon la peinture.
static func put(w: MineFloor, parent: Node3D, motif: String, at: Vector3, yaw: float, roll := 0.0, mirror := false,
		px := PX, mat := Callable()) -> MeshInstance3D:
	var m := mesh(motif, mirror, px)
	var mi := MeshInstance3D.new()
	mi.mesh = m[0]
	for i in m[1].size():
		var c := MuralArt.color(motif, m[1][i])
		var glows := MuralArt.glows(m[1][i])
		if mat.is_valid():
			mi.set_surface_override_material(i, mat.call(c, glows))
		else:
			mi.set_surface_override_material(i, RoomSkin.glow(w, c) if glows else w.surface("paint", tone(c)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll)
	mi.position = at + mi.basis.z * LIFT
	parent.add_child(mi)
	return mi


## Maillage d'un motif centré sur l'origine, face +z : une surface par caractère, une bande par suite de pixels.
static func mesh(motif: String, mirror := false, px := PX) -> Array:
	var key := "%s%s%.3f" % [motif, "~" if mirror else "", px]
	if _meshes.has(key):
		return _meshes[key]
	var rows: Array = MuralArt.MOTIFS[motif][1]
	var h := rows.size()
	var wd: int = rows[0].length()
	var chars := []
	for row in rows:
		for c in row:
			if c != "." and not c in chars:
				chars.append(c)
	var am := ArrayMesh.new()
	for c in chars:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.BACK)
		for y in h:
			var row: String = rows[y]
			if mirror:
				row = row.reverse()
			var x := 0
			while x < wd:
				if row[x] != c:
					x += 1
					continue
				var x1 := x
				while x1 < wd and row[x1] == c:
					x1 += 1
				var a := Vector2((x - wd / 2.0) * px, (h / 2.0 - y) * px)
				var b := Vector2((x1 - wd / 2.0) * px, (h / 2.0 - y - 1) * px)
				for p in [Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y)]:
					st.add_vertex(Vector3(p.x, p.y, 0))
				x = x1
		st.commit(am)
	_meshes[key] = [am, chars]
	return _meshes[key]


## Teinte opaque de la peinture à OPACITY sur le béton du mur (même calcul que FloorNumber).
static func tone(c: Color) -> Color:
	var wall: Color = ArtStyle.SURFACES.wall.tint
	return wall.srgb_to_linear().lerp(c.srgb_to_linear(), OPACITY).linear_to_srgb()
