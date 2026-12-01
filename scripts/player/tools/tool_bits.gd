class_name ToolBits
extends MultiMeshInstance3D
## Cubes des animations de déploiement (DeployAnims, joués par ToolDeploy dans la vue) : Téléportation, des petits cubes
## aux couleurs de l'outil qui volent vers les sommets de ses maillages puis s'effacent ; Pixelisation, l'outil
## grossièrement voxelisé (sommets regroupés par cases de CELLS, chaque case à la couleur de la pièce qui y pèse le
## plus, au prorata de sa surface : les grandes pièces du skin l'emportent, rien de mélangé) : des cubes francs, comme
## les blocs. Sommets et voxels calculés d'avance (prepare) par outil et skin (key), oubliés au changement (forget).

const CUBE := 0.022  # côté d'un cube de la Téléportation (m)
const FLYERS := 48  # cubes de la Téléportation
const CELLS := [0.07, 0.035]  # côté des pixels du premier palier, du second (m)
const FADE := 0.2  # Téléportation : les cubes s'effacent sur cette part de l'avancement après APPEAR

var _samples := {}  # key -> [sommets dans la vue, couleurs, poids]
var _voxels := {}  # key + palier -> [centres, couleurs]
var _shown := ""  # voxels affichés : key + palier


func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	multimesh.mesh = box
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func setup(w: MineFloor) -> void:
	var m: StandardMaterial3D = w.material(Color.WHITE).duplicate()
	m.vertex_color_use_as_albedo = true
	material_override = m


func clear() -> void:
	visible = false
	_shown = ""


## Calculs d'avance : sommets, et voxels des deux paliers (pixels).
func prepare(tool: Node3D, key: String, pixels: bool) -> void:
	var s := _sample(tool, key)
	if pixels:
		for level in [1, 2]:
			if not _voxels.has("%s%d" % [key, level]):
				_voxels["%s%d" % [key, level]] = _grid(s, CELLS[level - 1])


func forget() -> void:
	_samples.clear()
	_voxels.clear()
	clear()


func teleport(tool: Node3D, key: String, k: float) -> void:
	var s := _sample(tool, key)
	var pts: PackedVector3Array = s[0]
	var cols: PackedColorArray = s[1]
	var fade := 1.0 - clampf((k - DeployAnims.APPEAR) / FADE, 0.0, 1.0)
	visible = fade > 0.0 and not pts.is_empty()
	if not visible:
		return
	_shown = ""
	var n := mini(FLYERS, pts.size())
	if multimesh.instance_count != n:
		multimesh.instance_count = n
	var fly := 1.0 - pow(1.0 - clampf(k / DeployAnims.APPEAR, 0.0, 1.0), 3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in n:
		var j := int(float(i) * pts.size() / n)
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-0.4, 1)).normalized()
		var from := pts[j] + dir * rng.randf_range(0.15, 0.4)
		var spin := Basis.from_euler(Vector3(1, 2, 0) * (1.0 - fly) * rng.randf_range(2.0, 5.0))
		multimesh.set_instance_transform(i, Transform3D(spin.scaled(Vector3.ONE * CUBE * fade), from.lerp(pts[j], fly)))
		multimesh.set_instance_color(i, cols[j])


## Outil en gros pixels : palier 1 (CELLS[0]) ou 2 (CELLS[1]).
func voxels(tool: Node3D, key: String, level: int) -> void:
	visible = true
	var id := "%s%d" % [key, level]
	if _shown == id:
		return
	_shown = id
	if not _voxels.has(id):
		_voxels[id] = _grid(_sample(tool, key), CELLS[level - 1])
	var v: Array = _voxels[id]
	var at: PackedVector3Array = v[0]
	multimesh.instance_count = at.size()
	var size: float = CELLS[level - 1]
	for i in at.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), at[i]))
		multimesh.set_instance_color(i, v[1][i])


## Sommets des maillages visibles de l'outil (pas l'aura), dans le repère de la vue, avec la couleur de leur pièce.
func _sample(tool: Node3D, key: String) -> Array:
	if _samples.has(key):
		return _samples[key]
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	var weights := PackedFloat32Array()
	for mi: MeshInstance3D in tool.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.has_meta(ToolAura.META) or not _lit(mi, tool):
			continue
		var xf := tool.transform
		var chain := Transform3D.IDENTITY
		var n: Node = mi
		while n != tool:
			chain = (n as Node3D).transform * chain
			n = n.get_parent()
		xf = xf * chain
		var mat := mi.material_override as BaseMaterial3D
		var c := mat.albedo_color if mat else Color(0.6, 0.6, 0.62)
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var box := (xf * mi.mesh.get_aabb()).size
		var w := 2.0 * (box.x * box.y + box.y * box.z + box.x * box.z) / maxf(verts.size(), 1.0)  # sa surface, répartie
		for p in verts:
			pts.append(xf * p)
			cols.append(c)
			weights.append(w)
	_samples[key] = [pts, cols, weights]
	return _samples[key]


## Pièce montrée dans l'outil (pas une pépite cachée du réservoir).
static func _lit(mi: Node, tool: Node) -> bool:
	var n := mi
	while n != tool:
		if n is Node3D and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true


## Sommets regroupés par cases de côté cell : un cube par case, à la couleur qui y pèse le plus.
static func _grid(s: Array, cell: float) -> Array:
	var votes := {}  # case -> {couleur : poids}
	var pts: PackedVector3Array = s[0]
	var cols: PackedColorArray = s[1]
	var weights: PackedFloat32Array = s[2]
	for i in pts.size():
		var v: Dictionary = votes.get_or_add(Vector3i((pts[i] / cell).floor()), {})
		v[cols[i]] = float(v.get(cols[i], 0.0)) + weights[i]
	var at := PackedVector3Array()
	var out := PackedColorArray()
	for c: Vector3i in votes:
		var v: Dictionary = votes[c]
		var best: Color = v.keys()[0]
		for col: Color in v:
			if v[col] > v[best]:
				best = col
		at.append((Vector3(c) + Vector3.ONE * 0.5) * cell)
		out.append(best)
	return [at, out]
