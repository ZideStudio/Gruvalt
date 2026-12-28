class_name HologramBody
extends RefCounted
## Maillages lisses du corps des hologrammes (HologramRig) : un personnage réaliste, pas un bonhomme en pavés. Chaque
## pièce est un tube aux sections elliptiques qui s'évase et s'affine comme un membre (mollet, cuisse, poitrine,
## épaules), fermé en dôme aux deux bouts ; pivot à l'origine (l'articulation du haut), la pièce descend vers -y, l'avant
## vers -z. Bâtis une fois, partagés par tous. Exception voulue aux formes en pavés : c'est le rendu basse résolution de
## l'hologramme (HologramView) qui les pixelise. Mêmes conventions de facettes que HologramHead. Bassin, buste et
## arrière-bras forment un seul maillage à peau (trunk) : leurs jonctions plient sans trait.

const SEGMENTS := 14
## Sections de haut en bas : [y, demi-largeur (x), demi-épaisseur (z), décalage en z (avant < 0), décalage en x
## (facultatif, < 0 : vers le corps pour le bras droit, en miroir pour le gauche)].
const PARTS := {
	"pelvis": [[0.09, 0.14, 0.095, 0.0], [0.03, 0.165, 0.11, 0.005], [-0.04, 0.16, 0.105, 0.0],
		[-0.09, 0.12, 0.085, 0.0], [-0.12, 0.07, 0.06, 0.0]],
	"torso": [[0.6, 0.07, 0.06, 0.01], [0.565, 0.13, 0.08, 0.01], [0.51, 0.175, 0.095, 0.01], [0.44, 0.185, 0.11, 0.0],
		[0.36, 0.175, 0.115, -0.01], [0.26, 0.155, 0.105, 0.0], [0.15, 0.14, 0.095, 0.005], [0.04, 0.145, 0.1, 0.0]],
	"neck": [[0.13, 0.05, 0.055, 0.0], [0.0, 0.056, 0.058, 0.01]],
	"upper": [[0.06, 0.03, 0.04, 0.0, -0.06], [0.02, 0.045, 0.05, 0.0, -0.025], [-0.05, 0.052, 0.055, 0.0],
		[-0.18, 0.045, 0.047, 0.0], [-0.3, 0.038, 0.04, 0.0]],  # le haut remonte dans le buste : l'épaule en sort
	"fore": [[0.0, 0.04, 0.041, 0.0], [-0.07, 0.043, 0.04, 0.0], [-0.2, 0.031, 0.027, 0.0], [-0.27, 0.027, 0.021, 0.0]],
	"hand": [[0.0, 0.017, 0.028, 0.0], [-0.05, 0.02, 0.043, 0.0], [-0.1, 0.017, 0.044, 0.0],
		[-0.15, 0.012, 0.035, 0.0], [-0.175, 0.008, 0.02, 0.0]],  # paume tournée vers la cuisse
	"thumb": [[0.0, 0.014, 0.014, 0.0], [-0.04, 0.013, 0.012, 0.0], [-0.065, 0.009, 0.009, 0.0]],
	"thigh": [[0.04, 0.075, 0.08, 0.0], [-0.07, 0.085, 0.09, -0.01], [-0.24, 0.07, 0.075, -0.005],
		[-0.4, 0.055, 0.06, 0.0], [-0.44, 0.052, 0.056, 0.0]],
	"shin": [[0.02, 0.053, 0.056, 0.0], [-0.1, 0.054, 0.064, 0.015], [-0.2, 0.047, 0.055, 0.012],
		[-0.36, 0.034, 0.038, 0.0], [-0.43, 0.031, 0.034, 0.0]],
	## Pied, du talon à la pointe : [z, demi-largeur, demi-hauteur, hauteur du milieu] (semelle à -HologramRig.ANKLE).
	"foot": [[0.075, 0.028, 0.028, -0.045], [0.05, 0.04, 0.042, -0.033], [0.0, 0.043, 0.05, -0.025],
		[-0.07, 0.048, 0.04, -0.035], [-0.14, 0.048, 0.026, -0.047], [-0.19, 0.038, 0.018, -0.054],
		[-0.21, 0.022, 0.012, -0.058]],
}

static var _meshes := {}


static func mesh(part: String) -> ArrayMesh:
	if not _meshes.has(part):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tube(st, 0, PARTS[part], Vector3.ZERO, 1.0, Callable(), part == "foot")
		st.generate_normals()
		_meshes[part] = st.commit()
	return _meshes[part]


## Bassin, buste et arrière-bras d'un seul maillage, au repos dans le repère du corps (bassin à hip, épaules à
## shoulder), à peau sur les os de HologramRig : bassin 0, buste 1, épaules 2 (gauche) et 3 (droite). Le bas du buste
## reste avec le bassin, le haut du bras avec le buste : ils plient ensemble.
static func trunk(hip: float, shoulder: Vector3) -> ArrayMesh:
	if _meshes.has("trunk"):
		return _meshes.trunk
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Vector3(0, hip, 0)
	var n := _tube(st, 0, PARTS.pelvis, base, 1.0, func(_v: Vector3) -> Array: return [0, 0, 1.0])
	n += _tube(st, n, PARTS.torso, base, 1.0, func(v: Vector3) -> Array: return [1, 0, smoothstep(0.02, 0.2, v.y)])
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var at := base + Vector3(shoulder.x * side, shoulder.y, 0)
		n += _tube(st, n, PARTS.upper, at, side, func(v: Vector3) -> Array:
			return [2 + i, 1, 1.0 - smoothstep(-0.12, 0.03, v.y)])
	st.generate_normals()
	_meshes.trunk = st.commit()
	return _meshes.trunk


## Tube par ses sections, deux sections plus petites et un pôle à chaque bout (dômes), ajouté à st à partir du sommet
## first ; rend son nombre de sommets. at : son pivot ; side : miroir des décalages en x ; skin(v local) -> [os,
## autre os, poids du premier] ; flat : couché vers -z (pied).
static func _tube(st: SurfaceTool, first: int, rings: Array, at: Vector3, side: float, skin: Callable, flat := false) -> int:
	var all: Array = []
	for r: Array in rings:
		all.append([r[0], r[1], r[2], r[3], (r[4] if r.size() > 4 else 0.0) * side])
	var top: Array = all[0]
	var low: Array = all[-1]
	var r0 := minf(top[1], top[2])
	var r1 := minf(low[1], low[2])
	all.push_front([top[0] + r0 * 0.5, top[1] * 0.72, top[2] * 0.72, top[3], top[4]])
	all.append([low[0] - r1 * 0.5, low[1] * 0.72, low[2] * 0.72, low[3], low[4]])
	var verts: Array[Vector3] = [Vector3(top[4], top[0] + r0 * 0.75, top[3])]  # pôle du haut
	for ring: Array in all:
		for j in SEGMENTS:
			var ph := TAU * j / SEGMENTS
			verts.append(Vector3(cos(ph) * ring[1] + ring[4], ring[0], sin(ph) * ring[2] + ring[3]))
	verts.append(Vector3(low[4], low[0] - r1 * 0.75, low[3]))
	for v in verts:
		if skin.is_valid():
			var k: Array = skin.call(v)
			st.set_bones(PackedInt32Array([k[0], k[1], 0, 0]))
			st.set_weights(PackedFloat32Array([k[2], 1.0 - k[2], 0.0, 0.0]))
		st.add_vertex(_at(v, flat) + at)
	var bottom := first + verts.size() - 1
	var tail := bottom - SEGMENTS
	for j in SEGMENTS:
		var k := (j + 1) % SEGMENTS
		HologramHead.tri(st, first, first + 1 + k, first + 1 + j)
		HologramHead.tri(st, bottom, tail + j, tail + k)
	for i in all.size() - 1:
		var a := first + 1 + i * SEGMENTS
		var b := a + SEGMENTS
		for j in SEGMENTS:
			var k := (j + 1) % SEGMENTS
			HologramHead.tri(st, a + j, a + k, b + j)
			HologramHead.tri(st, a + k, b + k, b + j)
	return verts.size()


## Couché (pied) : l'axe du tube devient la longueur (z), son épaisseur la hauteur ; une rotation, les faces restent.
static func _at(v: Vector3, flat: bool) -> Vector3:
	return Vector3(-v.x, v.z, v.y) if flat else v
