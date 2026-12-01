class_name NeonRoom
extends RefCounted
## Salle du DLC Néon (RoomSkin) : la salle garde son béton clair ; tubes pastel, cyan au pied des murs, bleus sous le
## plafond, cadres de tubes autour de la porte palière, des fenêtres et du grand écran, d'une lueur douce (rien qui
## éblouisse). Collecteur, borne et terminal : CollectorSkins, SkinPalettes.

const CYAN := Color(0.5, 0.92, 1)
const BLUE := Color(0.42, 0.6, 1)  # pas de rose : il vire au violet sous le bloom
const TUBE := 0.04
const GLOW := 0.7  # intensité des tubes


static func build(w: MineFloor, root: Node3D, r: float) -> void:
	var cyan := RoomSkin.glow(w, CYAN, GLOW)
	var blue := RoomSkin.glow(w, BLUE, GLOW)
	var hw := Elevator.LANDING_W / 2 + 0.12
	for side in [-1, 1]:
		_tube(root, Vector3(side * (r - 0.04), 0.12, 0), Vector3(TUBE, TUBE, r * 2 - 0.2), cyan)
		_tube(root, Vector3(side * (r - 0.04), MineFloor.HEIGHT - 0.25, 0), Vector3(TUBE, TUBE, r * 2 - 0.2), blue)
		_tube(root, Vector3(0, MineFloor.HEIGHT - 0.25, side * (r - 0.04)), Vector3(r * 2 - 0.2, TUBE, TUBE), blue)
		_tube(root, Vector3(side * (r + hw) / 2, 0.12, -r + 0.04), Vector3(r - hw, TUBE, TUBE), cyan)  # de part et d'autre de la porte
	_tube(root, Vector3(0, 0.12, r - 0.04), Vector3(r * 2 - 0.2, TUBE, TUBE), cyan)
	_frame(root, Vector3(0, Elevator.DOOR_H / 2, -r + 0.06), Vector2(hw * 2, Elevator.DOOR_H + 0.12), 0.0, cyan)
	var span := r - RoomBuilder.WINDOW_GAP * 2
	for x in [-1, 1]:
		for z in [-1, 1]:
			_frame(root, Vector3(x * (r - 0.06), RoomBuilder.WINDOW_Y, z * (RoomBuilder.WINDOW_GAP + span / 2)),
				Vector2(span + 0.3, 1.3), PI / 2, blue)
	var screen := Board.fit(r)
	_frame(root, Vector3(0, Board.BOTTOM + screen.y / 2, r - 0.06), screen + Vector2(Board.BEZEL * 2 + 0.5, Board.BEZEL * 2 + 0.5), 0.0, cyan)


static func _tube(root: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rounded_box(size)
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Cadre de tubes de taille size (largeur, hauteur) centré en at, dans le plan du mur tourné de yaw.
static func _frame(root: Node3D, at: Vector3, size: Vector2, yaw: float, mat: Material) -> void:
	var f := Node3D.new()
	f.position = at
	f.rotation.y = yaw
	root.add_child(f)
	for s in [-1, 1]:
		_tube(f, Vector3(0, s * size.y / 2, 0), Vector3(size.x, TUBE, TUBE), mat)
		_tube(f, Vector3(s * size.x / 2, 0, 0), Vector3(TUBE, size.y, TUBE), mat)
