class_name FloorLights
extends RefCounted
## Balisage lumineux au sol d'un étage complet, cerné de noir : des croix en X autour de la grille (aux coins, plus
## une toutes les deux cellules sur chaque côté). Notre salle a son propre matériau, noté dans w.rig (RoomLights : le
## boss le colore, un événement l'éteint).

const MARGIN := 0.55  # recul des croix hors de la grille
const ARM := Vector2(0.34, 0.07)  # bras d'une croix : longueur, largeur
const RIM := 0.035  # épaisseur du cerne noir
const CROSS_COLOR := Color(1.0, 0.82, 0.4)


static func build(w: MineFloor, n: int) -> void:
	var a := n * MineFloor.CELL / 2.0 + MARGIN
	var between := floori(n / 2.0)
	var spots: Array[Vector2] = []
	for s in [-1, 1]:
		for t in [-1, 1]:
			spots.append(Vector2(s * a, t * a))
		for k in between:
			var c := (k - (between - 1) / 2.0) * 2.0 * MineFloor.CELL
			spots.append(Vector2(c, s * a))
			spots.append(Vector2(s * a, c))
	var cross_mat := w.material(CROSS_COLOR, true)
	if w.rival.is_empty():
		cross_mat = cross_mat.duplicate()
		w.rig.cross = cross_mat
	var arms: Array[Transform3D] = []
	for p in spots:
		for turn in [PI / 4, -PI / 4]:
			arms.append(Transform3D(Basis(Vector3.UP, turn), Vector3(p.x, 0, p.y)))
	_layer(w, _plane(ARM + Vector2.ONE * RIM * 2), arms, w.material(Color.BLACK), 0.005)
	_layer(w, _plane(ARM), arms, cross_mat, 0.009)


static func _plane(size: Vector2) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = size
	return p


## Une couche de marques posées à la hauteur y, en une seule MultiMesh.
static func _layer(w: MineFloor, mesh: Mesh, at: Array[Transform3D], mat: Material, y: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i].translated(Vector3.UP * y))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.level.add_child(mmi)
	return mmi
