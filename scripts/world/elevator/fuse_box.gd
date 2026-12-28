class_name FuseBox
extends Node3D
## Tableau électrique de la cabine : boîtier gris, capot tenu par quatre vis, étiquette de danger. Plus tard, on
## dévissera les vis (nœuds "Screw0" à "Screw3", groupe "fuse_screws") pour changer le fusible du dedans.
## Origine = centre du dos, contre la paroi ; façade vers +z local. En phase 2 (cabine abîmée par la chute), une fumée
## grise s'échappe du haut du capot (smoking).

const SIZE := Vector3(0.3, 0.42, 0.11)

var smoke := CPUParticles3D.new()


func setup(w: MineFloor) -> void:
	var front := SIZE.z + 0.012
	_part(SIZE, Vector3(0, 0, SIZE.z / 2), w.surface("cabin", Color(0.55, 0.56, 0.52)))
	_part(Vector3(SIZE.x - 0.02, SIZE.y - 0.02, 0.012), Vector3(0, 0, SIZE.z + 0.006), w.material(Color(0.62, 0.63, 0.6)))
	_part(Vector3(0.07, 0.07, 0.003), Vector3(0, 0.09, front + 0.0015), w.material(Color(0.95, 0.78, 0.1)))
	var mark := Label3D.new()
	mark.text = "!"
	mark.font = UiKit.TEXT_FONT
	mark.font_size = UiKit.size(40)
	mark.pixel_size = 0.0012
	mark.outline_size = 0
	mark.modulate = Color(0.05, 0.05, 0.05)
	mark.position = Vector3(0, 0.09, front + 0.004)
	add_child(mark)
	var steel := w.surface("steel", Color(0.6, 0.62, 0.65))
	var k := 0
	for x in [-1, 1]:
		for y in [-1, 1]:
			var screw := Node3D.new()
			screw.name = "Screw%d" % k
			screw.position = Vector3(x * (SIZE.x / 2 - 0.03), y * (SIZE.y / 2 - 0.03), front + 0.004)
			screw.rotation.z = randf() * PI  # fente tournée au hasard
			screw.add_to_group("fuse_screws")
			add_child(screw)
			var head := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.011
			hm.bottom_radius = 0.012
			hm.height = 0.006
			head.mesh = hm
			head.rotation.x = PI / 2
			head.material_override = steel
			screw.add_child(head)
			var slot := MeshInstance3D.new()
			slot.mesh = Shapes.box(Vector3(0.018, 0.003, 0.003))
			slot.position.z = 0.003
			slot.material_override = w.material(Color(0.08, 0.08, 0.08))
			screw.add_child(slot)
			k += 1
	_smoke(w)


## Fumée (Elevator, à chaque image) : seulement au changement.
func smoking(on: bool) -> void:
	if smoke.emitting != on:
		smoke.emitting = on


## Fumée en cubes de pixels, par la fente entre le capot et le boîtier, en haut : elle monte en s'étalant et
## s'efface. Dans le repère de la cabine (elle la suit pendant un trajet), éclairée par son plafonnier.
func _smoke(w: MineFloor) -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mesh := w.cube(0.035).duplicate() as BoxMesh
	mesh.material = m
	smoke.mesh = mesh
	smoke.amount = 14
	smoke.lifetime = 2.4
	smoke.emitting = false
	smoke.position = Vector3(0, SIZE.y / 2 - 0.01, SIZE.z + 0.01)
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	smoke.emission_box_extents = Vector3(SIZE.x / 2 - 0.03, 0.005, 0.008)
	smoke.direction = Vector3(0, 1, 0.5)
	smoke.spread = 25.0
	smoke.gravity = Vector3(0, 0.05, 0)
	smoke.initial_velocity_min = 0.06
	smoke.initial_velocity_max = 0.16
	smoke.damping_min = 0.02
	smoke.damping_max = 0.05
	smoke.angle_min = -30.0
	smoke.angle_max = 30.0
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.1
	var curve := Curve.new()  # elle s'étale
	curve.add_point(Vector2(0.0, 0.5))
	curve.add_point(Vector2(1.0, 1.8))
	smoke.scale_amount_curve = curve
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(0.2, 0.2, 0.21, 0.0), Color(0.3, 0.3, 0.31, 0.75), Color(0.5, 0.5, 0.52, 0.0)])
	smoke.color_ramp = g
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)


func _part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
