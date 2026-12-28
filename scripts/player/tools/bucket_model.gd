class_name BucketModel
extends RefCounted
## Maillages du seau (Bucket) : paroi blanche ouverte en haut, intérieur à l'ombre, bord roulé et nervure ; anse d'acier
## retombée vers l'arrière (elle ne cache pas le tas), poignée et ses trois LED ; oreilles ; tas de pépites (PILE),
## caché jusqu'au remplissage (Bucket._fill).


static func build(b: Bucket, w: MineFloor, skin: String) -> void:
	b.position = Bucket.REST
	b.rotation = Bucket.LOOK
	b.scale = Vector3.ONE * Bucket.SIZE
	var white := w.material(Color(0.93, 0.93, 0.9))
	var steel := w.material(Color(0.6, 0.62, 0.65))
	_cone(b, Bucket.TOP, Bucket.BOTTOM, Bucket.H, 0.0, white, false)  # paroi, ouverte en haut
	var inner := w.material(Color(0.78, 0.78, 0.76))
	_cone(b, Bucket.TOP - 0.006, Bucket.BOTTOM - 0.006, Bucket.H - 0.006, 0.003, inner, true)  # dedans, à l'ombre
	_ring(b, Bucket.TOP - 0.001, 0.012, Bucket.H / 2, white)  # bord roulé, par-dessus les deux parois
	_ring(b, lerpf(Bucket.BOTTOM, Bucket.TOP, 0.25) + 0.004, 0.004, -Bucket.H / 4, white)  # nervure
	# Anse : un fil d'acier d'une oreille à l'autre, retombée vers l'arrière : elle ne cache pas le tas.
	var bail := Node3D.new()
	bail.position.y = Bucket.H / 2 - 0.014
	bail.rotation.x = -0.55
	b.add_child(bail)
	var r := Bucket.TOP + 0.008
	var wire := CylinderMesh.new()
	wire.top_radius = 0.003
	wire.bottom_radius = 0.003
	wire.height = 2.0 * r * sin(PI / 18.0) + 0.002
	wire.radial_segments = 6
	for k in 9:
		var a := PI * (k + 0.5) / 9.0
		var seg := MeshInstance3D.new()
		seg.mesh = wire
		seg.position = Vector3(cos(a), sin(a), 0) * r
		seg.rotation.z = a  # l'axe du tronçon suit l'arc
		seg.material_override = steel
		bail.add_child(seg)
	var grip_mat := w.material(Color(0.16, 0.17, 0.19))
	var grip := _part(_tube(0.008, 0.045), Vector3(0, r, 0), grip_mat, bail)
	grip.rotation.z = PI / 2
	for k in 3:  # côté tourné vers le joueur, le seau penché
		b.leds.append(_part(Shapes.box(Vector3(0.006, 0.004, 0.003)), Vector3((k - 1) * 0.011, r, 0.0085), null, bail))
	for s in [-1, 1]:  # oreilles
		_part(Shapes.box(Vector3(0.008, 0.022, 0.018)), Vector3(s * (Bucket.TOP - 0.001), Bucket.H / 2 - 0.014, 0), steel, b)
	for layer in Bucket.PILE.size():
		var n: int = Bucket.PILE[layer][0]
		for k in n:
			var a := k * TAU / n + layer * 0.8 + randf_range(-0.25, 0.25)
			var rad: float = Bucket.PILE[layer][2] * randf_range(0.9, 1.05)
			var at := Vector3(cos(a), 0, sin(a)) * rad + Vector3(0, Bucket.H / 2 + Bucket.PILE[layer][1], 0)
			var nug := _part(w.cube(0.028), at + Vector3(randf_range(-0.004, 0.004), randf_range(-0.003, 0.003), 0), null, b)
			nug.rotation = Vector3(randf(), randf(), randf()) * TAU
			b.nugs.append(nug)
	SkinPalettes.tag(w, b, "bucket", {white: "body", steel: "steel", inner: "inner", grip_mat: "grip"}, skin)
	b.set_process(false)
	for nug in b.nugs:
		nug.visible = false
	VacuumGun.light(b.leds, 0.0, w)


static func _part(mesh: Mesh, pos: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _tube(radius: float, length: float) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 10
	return cm


## Tronc de cône debout, ouvert en haut ; inside : faces retournées, pour l'intérieur (le fond s'y voit d'en haut).
static func _cone(b: Bucket, top: float, bottom: float, h: float, y: float, mat: Material, inside: bool) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = 20
	cm.rings = 1
	cm.cap_top = false
	cm.flip_faces = inside
	_part(cm, Vector3(0, y, 0), mat, b)


static func _ring(b: Bucket, radius: float, thick: float, y: float, mat: Material) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = radius - thick / 2
	tm.outer_radius = radius + thick / 2
	tm.rings = 24
	tm.ring_segments = 6
	_part(tm, Vector3(0, y, 0), mat, b)
