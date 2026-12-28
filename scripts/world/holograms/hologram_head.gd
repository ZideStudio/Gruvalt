class_name HologramHead
extends RefCounted
## Tête des hologrammes (HologramRig) : un ovale imparfait, pour qu'on y lise une vraie tête et pas un pion. Ellipsoïde
## plus haut que large, crâne allongé vers l'arrière (+z), mâchoire plus étroite, menton, arcades, nez et oreilles à
## peine marqués, petites bosses fixes (pas de hasard : le même maillage chez tous, bâti une fois). Assez de facettes
## pour paraître lisse sous le liseré de Fresnel. Centre de la tête à l'origine, visage vers -z.

const RADII := Vector3(0.092, 0.122, 0.106)
const RINGS := 14
const SEGMENTS := 20

static var _mesh: ArrayMesh


static func mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.add_vertex(_shape(Vector3.UP))  # 0 : sommet
	for i in range(1, RINGS):
		var th := PI * i / RINGS
		for j in SEGMENTS:
			var ph := TAU * j / SEGMENTS
			st.add_vertex(_shape(Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))))
	var bottom := 1 + (RINGS - 1) * SEGMENTS
	st.add_vertex(_shape(Vector3.DOWN))
	for j in SEGMENTS:
		var k := (j + 1) % SEGMENTS
		tri(st, 0, 1 + k, 1 + j)
		var last := 1 + (RINGS - 2) * SEGMENTS
		tri(st, bottom, last + j, last + k)
	for i in RINGS - 2:
		var a := 1 + i * SEGMENTS
		var b := a + SEGMENTS
		for j in SEGMENTS:
			var k := (j + 1) % SEGMENTS
			tri(st, a + j, a + k, b + j)
			tri(st, a + k, b + k, b + j)
	st.generate_normals()
	_mesh = st.commit()
	return _mesh


## Point de la surface dans la direction d (unitaire).
static func _shape(d: Vector3) -> Vector3:
	var p := d * RADII
	var front := maxf(-d.z, 0.0)
	var low := maxf(-d.y, 0.0)
	if d.z > 0.0:
		p.z *= 1.0 + 0.1 * d.z * (1.0 - low)  # crâne plus long à l'arrière, pas la nuque
	p.x *= 1.0 - 0.24 * pow(low, 1.5)  # mâchoire plus étroite
	p.z *= 1.0 - 0.12 * low * front
	p.z -= 0.014 * exp(-pow((d.y + 0.78) / 0.14, 2.0) - pow(d.x / 0.3, 2.0)) * front  # menton
	p.z -= 0.009 * exp(-pow((d.y - 0.22) / 0.1, 2.0)) * pow(front, 3.0)  # arcades
	p.z -= 0.022 * exp(-pow((d.y + 0.08) / 0.13, 2.0) - pow(d.x / 0.09, 2.0)) * pow(front, 4.0)  # nez
	p.x += signf(d.x) * 0.013 * exp(-pow(d.y / 0.16, 2.0) - pow(d.z / 0.2, 2.0)) * pow(absf(d.x), 6.0)  # oreilles
	var bumps := 1.0 + 0.022 * sin(d.x * 7.1 + 1.3) * sin(d.y * 5.3 + 0.7) * sin(d.z * 6.7 + 2.1) \
		+ 0.012 * sin(d.x * 13.0 + d.z * 11.0 + 0.4)
	if d.x > 0.0:
		bumps += 0.015 * d.x  # un côté un peu plus fort que l'autre
	return p * bumps


## Triangle donné dans le sens direct vu de dehors, posé à l'envers : Godot veut les faces avant en sens horaire.
static func tri(st: SurfaceTool, a: int, b: int, c: int) -> void:
	st.add_index(a)
	st.add_index(c)
	st.add_index(b)
