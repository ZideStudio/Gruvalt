class_name VacuumModel
extends RefCounted
## Maillages de l'aspistolet (VacuumGun), aux couleurs du seau : corps blanc à bande noire où luit la jauge, réservoir
## vitré sur le dos entre deux bagues d'acier, buse cerclée qui s'évase, voyant ; dessous, poignée inclinée vers le
## joueur (plaquettes, talon), pontet et gâchette, tirée en aspirant et à chaque tir (pull).

const GRIP_AT := Vector3(0, -0.045, 0.095)  # pivot de la poignée, dans le bas du corps
const GRIP_RAKE := -0.28  # inclinaison de la poignée (rad) : le bas recule vers le joueur
const TRIGGER_AT := Vector3(0, -0.062, 0.035)  # pivot de la gâchette, sous le corps
const TRIGGER_REST := 0.15  # bas de la gâchette un peu vers l'avant (rad)
const TRIGGER_PULL := Vector2(-0.35, 0.006)  # gâchette tirée : rotation (rad), recul (m)


static func build(v: VacuumGun, w: MineFloor, skin: String) -> void:
	v.position = VacuumGun.REST
	var slate := w.material(SkinPalettes.TOOLS.vacuum.stock.slate)
	var brass := w.material(SkinPalettes.TOOLS.vacuum.stock.brass)
	var metal := w.material(SkinPalettes.TOOLS.vacuum.stock.metal)
	var band := w.material(SkinPalettes.TOOLS.vacuum.stock.band)
	var grip := w.material(SkinPalettes.TOOLS.vacuum.stock.grip)
	var plate := w.material(SkinPalettes.TOOLS.vacuum.stock.plate)
	_box(v, Vector3(0.13, 0.12, 0.26), Vector3(0, 0, 0.02), slate)
	_box(v, Vector3(0.136, 0.03, 0.2), Vector3(0, 0.03, 0.02), band)
	_lower(v, grip, plate, metal)
	# Réservoir vitré sur le dos, fermé par deux bagues.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.9, 1.0, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	_tube(0.045, 0.045, 0.17, Vector3(0, 0.1, 0.02), glass, v)
	for z in [-0.065, 0.105]:
		_tube(0.05, 0.05, 0.02, Vector3(0, 0.1, z), brass, v)
	for i in VacuumGun.SLOTS:
		var nug := MeshInstance3D.new()
		nug.mesh = w.cube(0.028)
		nug.position = Vector3(randf_range(-0.018, 0.018), 0.085 + randf_range(-0.008, 0.012), -0.05 + i * 0.015)
		nug.rotation = Vector3(randf(), randf(), randf()) * TAU
		nug.visible = false
		v.add_child(nug)
		v.tank.append(nug)
	# Buse : tube, bagues, pavillon évasé vers l'avant.
	v.nozzle.position.z = -0.11
	v.add_child(v.nozzle)
	_tube(0.028, 0.028, 0.24, Vector3(0, 0, -0.12), metal, v.nozzle)
	for z in [-0.05, -0.18]:
		_tube(0.035, 0.035, 0.016, Vector3(0, 0, z), brass, v.nozzle)
	_tube(0.03, 0.062, 0.07, Vector3(0, 0, -0.27), metal, v.nozzle)
	v.lamp.albedo_color = Color(0.2, 0.9, 0.4)
	v.lamp.emission_enabled = true
	v.lamp.emission = Color(0.2, 1.0, 0.45)
	_box(v, Vector3(0.012, 0.02, 0.02), Vector3(0.066, 0.0, -0.06), v.lamp)  # voyant
	for i in VacuumGun.GAUGE:  # de l'arrière vers la buse
		var g := MeshInstance3D.new()
		g.mesh = Shapes.box(Vector3(0.006, 0.014, 0.022))
		g.position = Vector3(-0.069, 0.03, 0.1 - i * 0.032)  # bande : y 0,015 à 0,045, z −0,08 à 0,12
		v.add_child(g)
		v.gauge.append(g)
	SkinPalettes.tag(w, v, "vacuum", {slate: "slate", brass: "brass", metal: "metal", band: "band", grip: "grip",
		plate: "plate"}, skin)


## Dessous : poignée inclinée (noyau, plaquettes en relief, talon), pontet ouvert sur elle, gâchette dedans.
static func _lower(v: VacuumGun, grip: Material, plate: Material, metal: Material) -> void:
	var g := Node3D.new()
	g.name = "Grip"
	g.position = GRIP_AT
	g.rotation.x = GRIP_RAKE
	v.add_child(g)
	_box(g, Vector3(0.044, 0.17, 0.054), Vector3(0, -0.085, 0), grip)  # le haut se perd dans le corps
	_box(g, Vector3(0.052, 0.11, 0.044), Vector3(0, -0.095, 0.003), plate)
	_box(g, Vector3(0.054, 0.016, 0.066), Vector3(0, -0.172, 0.004), grip)  # talon
	_box(v, Vector3(0.012, 0.008, 0.09), Vector3(0, -0.105, 0.04), metal)  # pontet : dessous, jusqu'à la poignée
	_box(v, Vector3(0.012, 0.05, 0.008), Vector3(0, -0.082, -0.005), metal)  # et devant, jusqu'au corps
	v.trigger = Node3D.new()
	v.trigger.position = TRIGGER_AT
	v.add_child(v.trigger)
	_box(v.trigger, Vector3(0.01, 0.034, 0.012), Vector3(0, -0.017, 0), metal)
	pull(v.trigger, 0.0)


## Gâchette à k (0 : relâchée, 1 : tirée à fond).
static func pull(trigger: Node3D, k: float) -> void:
	trigger.rotation.x = TRIGGER_REST + TRIGGER_PULL.x * k
	trigger.position.z = TRIGGER_AT.z + TRIGGER_PULL.y * k


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


## Cylindre couché le long de z ; back : rayon côté joueur, front : côté buse.
static func _tube(back: float, front: float, length: float, pos: Vector3, mat: Material, parent: Node3D) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = back
	cm.bottom_radius = front
	cm.height = length
	cm.radial_segments = 16
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.rotation.x = PI / 2  # haut du cylindre vers +z (le joueur), bas vers la buse
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
