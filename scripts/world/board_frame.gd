class_name BoardFrame
extends RefCounted
## Coque du grand écran (pages et logique : Board) : cadre noir incurvé comme l'écran, voyant rouge, et une
## rangée de LED tout autour de l'arrière, cachée par le cadre de face mais visible de côté. Avec les lampes
## posées derrière, elles éclairent le mur pendant les événements (Board.leds, Board.led_pattern : une couleur par
## LED, en alternance le long des rangées) ; éteintes le reste du temps.
## Origine = centre de la face avant ; l'axe de courbure est devant, en (0, ·, Board.radius()).

const LED_STEP := 0.3  # écart entre deux LED
const LED_INSET := 0.12  # retrait des LED par rapport au bord du cadre
const LIGHT_STEP := 4.0  # écart entre deux lampes de mur


static func build(b: Board, w: MineFloor) -> void:
	var radius := b.radius()
	var height := b.dims.y + Board.BEZEL * 2
	var half := (b.dims.x / 2 + Board.BEZEL) / radius
	var frame := MeshInstance3D.new()
	frame.mesh = Shapes.arc_slab(radius, half, height, Board.DEPTH, 32)
	frame.material_override = w.material(Color(0.05, 0.05, 0.055))
	b.add_child(frame)
	var col := CollisionShape3D.new()
	col.shape = frame.mesh.create_trimesh_shape()
	b.add_child(col)
	var corner := (b.dims.x / 2 + Board.BEZEL / 2) / radius
	var led := MeshInstance3D.new()
	led.mesh = Shapes.rounded_box(Vector3(0.1, 0.1, 0.02))
	led.material_override = w.material(Color(0.9, 0.15, 0.1), true)
	led.position = Shapes.arc_point(radius - 0.01, corner, -b.dims.y / 2 - Board.BEZEL / 2, radius)
	led.rotation.y = -corner
	b.add_child(led)
	# LED : en haut et en bas, puis sur les côtés, à l'arrière de la coque.
	var back := radius + Board.DEPTH + 0.015
	var edge := half - LED_INSET / radius
	var at: Array[Transform3D] = []
	var parity := PackedByteArray()
	var count := ceili(edge * 2 * radius / LED_STEP)
	for i in count + 1:
		var a := lerpf(-edge, edge, float(i) / count)
		for y in [height / 2 - LED_INSET, -height / 2 + LED_INSET]:
			at.append(Transform3D(Basis(Vector3.UP, -a), Shapes.arc_point(back, a, y, radius)))
			parity.append(i % 2)
	var rows := ceili((height - LED_INSET * 2) / LED_STEP)
	for a in [-edge, edge]:
		for i in range(1, rows):
			at.append(Transform3D(Basis(Vector3.UP, -a), Shapes.arc_point(back, a, lerpf(-height / 2, height / 2, float(i) / rows), radius)))
			parity.append(i % 2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Shapes.rounded_box(Vector3(0.06, 0.03, 0.03))
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var leds := MultiMeshInstance3D.new()
	leds.multimesh = mm
	leds.material_override = b.led_mat
	b.add_child(leds)
	b.led_mm = mm
	b.led_parity = parity
	# Lampes du mur, posées derrière la coque : masquées tant que les LED sont éteintes (elles ne coûtent rien).
	var lamps := ceili(b.dims.x / LIGHT_STEP)
	for i in lamps:
		var a := lerpf(-edge, edge, (i + 0.5) / lamps)
		var l := OmniLight3D.new()
		l.position = Shapes.arc_point(back + 0.1, a, 0.0, radius)
		l.omni_range = 7.0
		l.light_energy = 2.0
		l.light_volumetric_fog_energy = 0.0
		l.light_cull_mask = MineFloor.ROOM_LIGHTS
		l.visible = false
		b.add_child(l)
		b.wall_lights.append(l)
