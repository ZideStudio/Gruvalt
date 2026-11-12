class_name GridSpots
extends RefCounted
## Quatre projecteurs accrochés au plafond, dans ses quatre coins, braqués sur la grille : ils éclairent les
## blocs de biais, de tous les côtés, aussi fort sur leur dessus que l'ancien projecteur de l'extracteur. Notre salle
## les note dans w.rig (RoomLights : un événement les éteint, le boss les passe en rouge faible).

const LUX := 0.47  # éclairement visé sur le dessus des blocs (celui de l'ancien projecteur vertical)
const BOSS_LUX := 0.66  # étage de boss (l'ancien projecteur y forçait aussi)
const TARGET_Y := 1.0  # point visé, au milieu de la grille
const WALL_GAP := 0.4  # recul des deux murs du coin
const DROP := 0.35  # de la platine au plafond à la tête du projecteur
const REACH := 1.6  # portée, en multiple de la distance à la grille
const COLOR := Color(1.0, 0.97, 0.92)
const SHADOW_BLUR := 3.0  # ombres floues : approximatives, celles des outils comprises (atlas réduit à 2048)
const CONTACT := 0.08  # décollement de l'ombre le long du rayon (m) : assez pour que le flou n'ombre pas le sol lui-même

static var _lens_mat: StandardMaterial3D


## reach : demi-largeur de ce qu'il faut éclairer (l'ouverture de l'extracteur) ; r : demi-côté de la salle.
static func build(w: MineFloor, reach: float, r: float, boss: bool) -> void:
	var own := w.rival.is_empty()
	var lens := _lens()
	if own:
		lens = lens.duplicate()
		w.rig.merge({"grid_spots": [], "grid_lens": lens})
	var metal := w.material(Color(0.13, 0.13, 0.14))
	var target := Vector3(0, TARGET_Y, 0)
	var b := r - WALL_GAP
	for at in [Vector3(-b, 0, -b), Vector3(b, 0, -b), Vector3(-b, 0, b), Vector3(b, 0, b)]:
		var mount := Node3D.new()
		mount.position = at + Vector3.UP * MineFloor.HEIGHT
		mount.rotation = Vector3(w.rng.randf_range(-0.03, 0.03), w.rng.randf_range(-0.1, 0.1), w.rng.randf_range(-0.03, 0.03))
		w.level.add_child(mount)
		_mesh(mount, Shapes.rounded_box(Vector3(0.36, 0.05, 0.36)), Vector3.DOWN * 0.025, metal)
		_mesh(mount, Shapes.rounded_box(Vector3(0.07, DROP, 0.07)), Vector3.DOWN * DROP / 2, metal)
		var head := Node3D.new()
		var from: Vector3 = mount.position + Vector3.DOWN * DROP
		w.level.add_child(head)
		head.transform = Transform3D(Basis.looking_at(target - from), from)
		var body := CylinderMesh.new()  # pavillon, ouvert vers -z (la grille)
		body.top_radius = 0.13
		body.bottom_radius = 0.19
		body.height = 0.42
		var shell := _mesh(head, body, Vector3.ZERO, metal)
		shell.rotation.x = PI / 2
		var glass := CylinderMesh.new()
		glass.top_radius = 0.16
		glass.bottom_radius = 0.16
		glass.height = 0.02
		glass.rings = 1
		var face := _mesh(head, glass, Vector3.FORWARD * 0.21, lens)
		face.rotation.x = PI / 2
		head.add_child(_light(w, target - from, reach, boss, own))


## Projecteur dont l'éclairement du dessus de la grille vaut LUX, quelle que soit la taille de la salle : l'atténuation
## de Godot (1/d, fenêtre de portée) et l'incidence rasante compensées, partagé entre les quatre.
static func _light(w: MineFloor, to: Vector3, reach: float, boss: bool, own: bool) -> SpotLight3D:
	var d := to.length()
	var spot := SpotLight3D.new()
	spot.position = Vector3.FORWARD * 0.24
	spot.spot_range = d * REACH
	spot.spot_angle = rad_to_deg(atan2(reach + 3.5, d))  # la grille et ses abords, bord du cône adouci
	spot.spot_angle_attenuation = 2.0
	var window := pow(maxf(1.0 - pow(1.0 / REACH, 4.0), 0.0), 2.0)
	var incidence := -to.y / d
	spot.light_energy = (BOSS_LUX if boss else LUX) * d / (4.0 * window * incidence)
	spot.light_color = COLOR
	spot.light_cull_mask = MineFloor.ROOM_LIGHTS
	if own:
		spot.light_volumetric_fog_energy = 0.5  # quatre faisceaux dans la brume, là où il n'y en avait qu'un
		spot.shadow_blur = SHADOW_BLUR
		# Biais faibles, sinon l'ombre décolle des pieds. Celui de profondeur se paie en proportion de la portée, longue
		# ici : 0,015 décollait l'ombre d'environ 0,8 m le long du rayon (≈ 2 × portée × biais), effaçant le bas des
		# jambes ; il est donc rapporté à la portée. normal_bias se compte en texels (doublés par l'atlas réduit).
		# L'atlas en 32 bits (project.godot) donne la précision : en 16 bits, la profondeur au sol avance par paliers
		# et l'ombre du bas des jambes en mouvement sautait de l'un à l'autre.
		spot.shadow_normal_bias = 0.5
		spot.shadow_bias = CONTACT / (2.0 * spot.spot_range)
		w.look.shadow(spot)
		w.rig.grid_spots.append(spot)
	else:
		spot.light_volumetric_fog_energy = 0.0
	return spot


static func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # rien entre le projecteur et la grille
	parent.add_child(mi)
	return mi


static func _lens() -> StandardMaterial3D:
	if _lens_mat == null:
		_lens_mat = StandardMaterial3D.new()
		_lens_mat.albedo_color = COLOR
		_lens_mat.emission_enabled = true
		_lens_mat.emission = COLOR
		_lens_mat.emission_energy_multiplier = 3.0
	return _lens_mat
