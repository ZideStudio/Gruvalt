class_name RoombotModel
extends Node3D
## Maquette d'un Roombot : coque ronde, pare-chocs, visière, brosse latérale ; au-dessus, une section de verre où l'on
## voit ses pépites, réduites à presque rien, en petit tas ; couvercle orange et antenne lumineuse (verte : de la place,
## rouge qui clignote : plein ; éteinte : rangé, ou hors service pendant un boss). Le couvercle saute quand il se vide.
## Avant : -z.

const SHELL := Color(0.72, 0.72, 0.75)
const DARK := Color(0.12, 0.12, 0.13)
const LID := Color(0.95, 0.45, 0.1)
const GREEN := Color(0.25, 1.0, 0.35)
const RED := Color(1.0, 0.15, 0.1)
const OFF := Color(0.16, 0.17, 0.16)  # voyant éteint
const NUG := 0.045  # côté d'une pépite miniature (une vraie : Fragment.SIZE)
const GLASS_R := 0.3
const GLASS := Vector2(0.24, 0.4)  # bas et haut de la section de verre
const SLOTS := 64  # places du petit tas (capacité au-delà : le tas ne grandit plus)
const BLINK := 0.25  # demi-période du voyant rouge (s)

static var _meshes := {}
static var _glass: StandardMaterial3D
static var _slots: Array[Transform3D] = []

var w: MineFloor
var lid := Node3D.new()
var bulb := MeshInstance3D.new()
var brush := Node3D.new()
var heap := MultiMesh.new()
var _lit := Color.BLACK
var _brush := 0.0  # vitesse de la brosse (rad/s)
var _blink := 0.0


func setup(world: MineFloor, nug_mat: Material) -> void:
	w = world
	_part(_cylinder(0.42, 0.04), Vector3(0, 0.03, 0), w.material(Color(0.05, 0.05, 0.06)))
	_part(_cylinder(0.45, 0.19), Vector3(0, 0.145, 0), w.material(SHELL))
	_part(_cylinder(0.465, 0.07), Vector3(0, 0.11, 0), w.material(DARK))
	var visor := _part(Shapes.rounded_box(Vector3(0.36, 0.06, 0.08)), Vector3(0, 0.19, -0.41), w.material(Color(0.04, 0.04, 0.06)))
	visor.rotation.y = 0.02
	for s in [-1, 1]:
		_part(Shapes.rounded_box(Vector3(0.05, 0.025, 0.02)), Vector3(s * 0.08, 0.195, -0.455), w.material(Color(0.6, 0.95, 1.0), true))
	var glass := _part(_cylinder(GLASS_R, GLASS.y - GLASS.x), Vector3(0, (GLASS.x + GLASS.y) / 2, 0), _glass_material())
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heap(nug_mat)
	lid.position.y = GLASS.y
	add_child(lid)
	_part(_cylinder(0.33, 0.045), Vector3(0, 0.0225, 0), w.material(LID), lid)
	_part(_cylinder(0.012, 0.32), Vector3(0.04, 0.2, 0.2), w.material(DARK), lid).rotation.z = -0.08
	bulb.mesh = _sphere(0.045)
	bulb.position = Vector3(0.025, 0.38, 0.2)
	lid.add_child(bulb)
	brush.position = Vector3(-0.33, 0.025, -0.3)
	add_child(brush)
	for k in 3:
		var arm := _part(Shapes.rounded_box(Vector3(0.2, 0.012, 0.025)), Vector3.ZERO, w.material(Color(0.3, 0.3, 0.32)), brush)
		arm.rotation.y = k * TAU / 3
		arm.position = Basis(Vector3.UP, k * TAU / 3) * Vector3(0.1, 0, 0)
	w.look.detail(brush, 2)
	SkinPalettes.tag(w, self, "roombot", {w.material(SHELL): "shell", w.material(DARK): "dark", w.material(LID): "lid"})
	light(false, true, 0.0)


## Voyant de l'antenne : vert, rouge qui clignote quand le robot est plein, éteint (dark) quand il est rangé.
func light(full: bool, dark: bool, delta: float) -> void:
	_blink = fmod(_blink + delta, BLINK * 2)
	var c := OFF if dark else GREEN if not full else RED if _blink < BLINK else RED.darkened(0.7)
	if c != _lit:
		_lit = c
		bulb.material_override = w.material(c, c == GREEN or c == RED)


## Une pépite avalée : une de plus sur le petit tas, à la couleur de son minerai.
func add(c: Color) -> void:
	var i := heap.visible_instance_count
	if i < SLOTS:
		heap.set_instance_color(i, c)
		heap.visible_instance_count = i + 1


func clear() -> void:
	heap.visible_instance_count = 0


## Vidage : le couvercle saute, penche, puis retombe en place.
func pop() -> void:
	var t := lid.create_tween()
	t.tween_property(lid, "position:y", GLASS.y + 0.7, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(lid, "rotation", Vector3(randf_range(-0.6, 0.6), randf_range(-1, 1), randf_range(-0.6, 0.6)), 0.14)
	t.tween_property(lid, "position:y", GLASS.y, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(lid, "rotation", Vector3.ZERO, 0.3)


## Brosse latérale, d'autant plus vive qu'il roule vite ; robot arrêté (on faux), elle ralentit jusqu'à s'immobiliser.
func roll(delta: float, speed: float, on := true) -> void:
	_brush = move_toward(_brush, 5.0 + speed * 6.0 if on else 0.0, delta * 15.0)
	brush.rotate_y(-delta * _brush)


## Tas de pépites miniatures : places tirées une fois (le centre monte avant les bords), couleurs par instance.
func _heap(mat: Material) -> void:
	if _slots.is_empty():
		_make_slots()
	heap.transform_format = MultiMesh.TRANSFORM_3D
	heap.use_colors = true
	heap.mesh = _box(NUG)
	heap.instance_count = SLOTS
	for i in SLOTS:
		heap.set_instance_transform(i, _slots[i])
	heap.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = heap
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


static func _make_slots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var step := NUG + 0.012
	var spots := []
	for layer in 3:
		var rad := GLASS_R - 0.05 - layer * 0.07
		var n := int(rad / step)
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var p := Vector2(i, j) * step + Vector2(rng.randf_range(-0.006, 0.006), rng.randf_range(-0.006, 0.006))
				if p.length() > rad:
					continue
				var at := Vector3(p.x, GLASS.x + NUG / 2 + 0.006 + layer * (NUG + 0.003), p.y)
				var basis := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)))
				spots.append([layer * 0.07 + p.length() * 0.4 + rng.randf() * 0.03, Transform3D(basis, at)])
	spots.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(SLOTS, spots.size()):
		_slots.append(spots[k][1])


func _part(mesh: Mesh, pos: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _cylinder(r: float, h: float) -> CylinderMesh:
	var key := "c%.3f_%.3f" % [r, h]
	if not _meshes.has(key):
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = h
		c.radial_segments = 24
		c.rings = 1
		_meshes[key] = c
	return _meshes[key]


static func _sphere(r: float) -> SphereMesh:
	var key := "s%.3f" % r
	if not _meshes.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2
		s.radial_segments = 12
		s.rings = 6
		_meshes[key] = s
	return _meshes[key]


static func _box(size: float) -> BoxMesh:
	var key := "b%.3f" % size
	if not _meshes.has(key):
		var b := BoxMesh.new()
		b.size = Vector3.ONE * size
		_meshes[key] = b
	return _meshes[key]


static func _glass_material() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(0.7, 0.88, 1.0, 0.2)
		_glass.roughness = 0.05
	return _glass
