class_name FloorNumber
extends RefCounted
## Numéro de l'étage peint sur le mur de la gaine, du sol au plafond, centré sur la porte palière : gris foncé ; sur un
## étage de boss, blanc franc et propre (surface « boss_paint »), sur le mur presque noir. Maillage des contours exacts des glyphes (TextMesh, sans les marges de la police),
## découpé autour de l'ouverture de la porte : rien n'est peint sur les battants ni sur la cabine. Surface « paint » :
## le béton du mur (même motif fixé au monde), teinté.

const GREY := Color(0.17, 0.17, 0.18)
const WHITE := Color(0.88, 0.88, 0.88)  # numéro d'un étage de boss, plein, sans fondu dans le béton
const OPACITY := 0.3  # peinture passée, presque fondue dans le béton
const LIFT := 0.005  # décollé du mur : pas de scintillement, trop peu pour que les contours l'encrent

static var _meshes := {}  # texte -> ArrayMesh, partagé par les salles voisines et les coques


static func paint(w: MineFloor, f: int, r: float) -> void:
	if f >= 0 or f < int(Economy.data.floor_min):
		return  # le 0, la coque sous le premier étage (montée du tutoriel) : pas des étages de la mine
	var mi := MeshInstance3D.new()
	mi.name = "FloorNumber"  # AnomalyDecor : un faux numéro
	mi.mesh = _mesh(str(f))
	mi.material_override = w.surface("boss_paint", WHITE) if Economy.is_boss(f) else w.surface(RoomSkin.prefix(w, f) + "paint", tone(GREY))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.z = -r + LIFT
	w.level.add_child(mi)


static func _mesh(text: String) -> ArrayMesh:
	if _meshes.has(text):
		return _meshes[text]
	var tm := TextMesh.new()
	tm.font = UiKit.TEXT_FONT
	tm.font_size = 120
	tm.depth = 0.0
	tm.text = text
	var arrays := tm.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.is_empty():
		idx = PackedInt32Array(range(verts.size()))
	var box := _bounds(verts)
	# Centrage sur les chiffres seuls : le « - » se place à leur gauche, à sa distance dans la police.
	tm.text = text.trim_prefix("-")
	var digits := _bounds(tm.get_mesh_arrays()[Mesh.ARRAY_VERTEX])
	var k := MineFloor.HEIGHT / box.size.y
	var mid := box.end.x - digits.size.x / 2
	var pts: Array[Vector2] = []
	for v in verts:
		pts.append(Vector2((v.x - mid) * k, (v.y - box.position.y) * k))
	var hw := Elevator.LANDING_W / 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for t in range(0, idx.size(), 3):
		var tri := [pts[idx[t]], pts[idx[t + 1]], pts[idx[t + 2]]]
		# Trois zones convexes autour de l'ouverture (|x| < hw, sous DOOR_H) : à gauche, à droite, au-dessus.
		var above := _clip(_clip(_clip(tri, 0, -hw, true), 0, hw, false), 1, Elevator.DOOR_H, true)
		for part in [_clip(tri, 0, -hw, false), _clip(tri, 0, hw, true), above]:
			for i in range(1, part.size() - 1):  # en éventail : le sens des triangles est conservé
				for p in [part[0], part[i], part[i + 1]]:
					st.add_vertex(Vector3(p.x, p.y, 0))
	_meshes[text] = st.commit()
	return _meshes[text]


static func _bounds(verts: PackedVector3Array) -> AABB:
	var box := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box = box.expand(v)
	return box


## Teinte opaque qui rend la peinture à OPACITY sur le béton du mur : même motif, donc mélange des teintes (en
## linéaire, comme un vrai fondu) ; pas de transparence à trier ni à payer.
static func tone(c: Color) -> Color:
	var wall: Color = ArtStyle.SURFACES.wall.tint
	return wall.srgb_to_linear().lerp(c.srgb_to_linear(), OPACITY).linear_to_srgb()


## Polygone convexe coupé par le demi-plan p[axis] >= value (keep_above) ou p[axis] <= value (Sutherland-Hodgman).
static func _clip(poly: Array, axis: int, value: float, keep_above: bool) -> Array:
	var s := 1.0 if keep_above else -1.0
	var out := []
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var da := (a[axis] - value) * s
		var db := (b[axis] - value) * s
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out
