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
	var cross_mat := w.material(CROSS_COLOR, true)
	if w.rival.is_empty():
		cross_mat = cross_mat.duplicate()
		w.rig.cross = cross_mat
	var layers := draw(w, spots(n), cross_mat, w.level)
	if w.rival.is_empty():  # FreezeEvent les cache le temps de sa ligne d'arrivée
		w.rig.cross_layers = layers


## Côté du carré des croix de l'étage f : la grille, ou l'ouverture de l'extracteur géant d'un boss.
static func marks(f: int) -> int:
	var n := Economy.grid_size(f)
	return roundi(Extractor.reach(f, n, MineFloor.room_half(n)) * 2) if Economy.is_boss(f) else n


## Centres des croix autour d'une grille n×n : aux coins, plus une toutes les deux cellules sur chaque côté.
static func spots(n: int) -> Array[Vector2]:
	var a := n * MineFloor.CELL / 2.0 + MARGIN
	var between := floori(n / 2.0)
	var out: Array[Vector2] = []
	for s in [-1, 1]:
		for t in [-1, 1]:
			out.append(Vector2(s * a, t * a))
		for k in between:
			var c := (k - (between - 1) / 2.0) * 2.0 * MineFloor.CELL
			out.append(Vector2(c, s * a))
			out.append(Vector2(s * a, c))
	return out


## Croix aux centres at (x, z), cernées de noir, sous parent : les deux couches (cerne, croix) ; size : leur échelle.
static func draw(w: MineFloor, at: Array[Vector2], mat: Material, parent: Node3D, size := 1.0) -> Array[MultiMeshInstance3D]:
	var arms: Array[Transform3D] = []
	for p in at:
		for turn in [PI / 4, -PI / 4]:
			arms.append(Transform3D(Basis(Vector3.UP, turn), Vector3(p.x, 0, p.y)))
	var out: Array[MultiMeshInstance3D] = [_layer(parent, _plane((ARM + Vector2.ONE * RIM * 2) * size), arms,
		w.material(Color.BLACK), 0.005), _layer(parent, _plane(ARM * size), arms, mat, 0.009)]
	return out


static func _plane(size: Vector2) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = size
	return p


## Une couche de marques posées à la hauteur y, en une seule MultiMesh.
static func _layer(parent: Node3D, mesh: Mesh, at: Array[Transform3D], mat: Material, y: float) -> MultiMeshInstance3D:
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
	parent.add_child(mmi)
	return mmi
