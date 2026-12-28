class_name TurnGesture
extends RefCounted
## Tourner du regard autour d'un pivot (vanne de la fuite de gaz, GasValve ; vis du tableau électrique, FuseScrew) :
## le point visé dans le plan du pivot, son angle d'une image à l'autre, et les flèches courbes qui montrent le sens.

const CORE := 0.04  # regard trop près du centre : l'angle n'y veut rien dire (m)
const ARC := 1.1  # étendue de chaque flèche (rad)


## Angle du regard autour de pivot (plan xy de pivot, rad), NAN s'il ne croise pas ce plan ou passe trop près du
## centre (core). spin : rotation propre de pivot, retirée (l'angle se lit dans son support).
static func angle(cam: Camera3D, pivot: Node3D, spin := 0.0, core := CORE) -> float:
	var dir := -cam.global_basis.z
	var n := pivot.global_basis.z
	var along := dir.dot(n)
	if absf(along) < 0.05:
		return NAN
	var hit := cam.global_position + dir * (pivot.global_position - cam.global_position).dot(n) / along
	var local := (pivot.global_transform.affine_inverse() * hit).rotated(Vector3.BACK, spin)
	if Vector2(local.x, local.y).length() < core:
		return NAN
	return atan2(local.y, local.x)


## Rotation du regard depuis l'angle d'avant (prev), sens horaire vu de face : positif ; NAN sans angle d'avant.
static func step(prev: float, now: float) -> float:
	if is_nan(prev) or is_nan(now):
		return NAN
	return -wrapf(now - prev, -PI, PI)


## Deux flèches courbes (en haut, en bas) au rayon r, pointées dans le sens turn (1 horaire, -1 antihoraire), larges
## de half × 2, pointe longue de tip (rad), dans un nœud à poser devant le pivot.
static func arrows(r: float, turn: float, color: Color, half := 0.025, tip := 0.22) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mid in [PI / 2.0, -PI / 2.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = _arc(mid, r, turn, half, tip)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


## Flèche courbe centrée sur l'angle mid : un ruban, puis sa pointe.
static func _arc(mid: float, r: float, turn: float, half: float, tip: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var go := -turn  # horaire, vu de face : l'angle baisse
	var a0 := mid - go * ARC / 2.0
	var a1 := mid + go * ARC / 2.0 - go * tip  # le ruban s'arrête où la pointe commence
	var n := 12
	for i in n:
		var u := lerpf(a0, a1, float(i) / n)
		var v := lerpf(a0, a1, float(i + 1) / n)
		var p := [_at(u, r - half), _at(u, r + half), _at(v, r + half), _at(v, r - half)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(p[k])
	for k in [_at(a1, r - half * 3.2), _at(a1, r + half * 3.2), _at(mid + go * ARC / 2.0, r)]:
		st.add_vertex(k)
	return st.commit()


static func _at(a: float, r: float) -> Vector3:
	return Vector3(cos(a), sin(a), 0.0) * r
