class_name Snack
extends RefCounted
## Le panini (micro-ondes, Microwave) : un sandwich pressé long et arrondi, pain croustillant rayé de grill, garniture
## de burger qui déborde aux deux bouts (steak, fromage fondu, oignons, cornichons, sauce). Modèle partagé par l'assiette
## (MicrowaveFood), la main du joueur (SnackUse) et l'objet jeté (ToolItem « panini »). Origine au centre, long selon x.

const LENGTH := 0.36  # plus grand côté (m) : le micro-ondes est fait pour le recevoir
const BREAD := Color(0.86, 0.62, 0.3)
const GRILL := Color(0.45, 0.27, 0.12)


static func model(w: MineFloor) -> Node3D:
	var root := Node3D.new()
	var crust := w.material(BREAD)
	var grill := w.material(GRILL)
	for part in [[-0.034, 0.9], [0.034, 1.0]]:  # pain du dessous, plus plat, et pain du dessus
		var bun := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.052
		cap.height = LENGTH - 0.02
		cap.radial_segments = 12
		cap.rings = 4
		bun.mesh = cap
		bun.material_override = crust
		bun.rotation.z = PI / 2.0
		bun.position.y = part[0]
		bun.scale = Vector3(1.0, 1.0, 1.15)
		bun.scale.x = 0.62 * part[1]  # (rotation z : x devient la hauteur)
		root.add_child(bun)
	for k in 4:  # marques du grill sur le dessus
		var line := MeshInstance3D.new()
		line.mesh = Shapes.box(Vector3(0.012, 0.004, 0.09))
		line.material_override = grill
		line.position = Vector3(-0.1 + k * 0.067, 0.084, 0.0)
		line.rotation.y = 0.35
		root.add_child(line)
	var layers := [[Color(0.38, 0.2, 0.1), 0.0, 0.026], [Color(1.0, 0.8, 0.2), 0.022, 0.012], [Color(0.45, 0.72, 0.3), -0.02, 0.012], [Color(0.85, 0.3, 0.2), 0.036, 0.008]]
	for l in layers:  # garniture : steak, fromage, salade, sauce ; un peu plus longue que le pain
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.box(Vector3(LENGTH - 0.01, l[2], 0.1))
		mi.material_override = w.material(l[0])
		mi.position.y = l[1]
		root.add_child(mi)
	return root
