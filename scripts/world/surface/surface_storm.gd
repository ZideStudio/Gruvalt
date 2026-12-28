class_name SurfaceStorm
extends Node3D
## Orage du vrai paysage du 0 (Surface) : de temps en temps, les nuages s'illuminent par à-coups (SurfaceSky.flash) et
## le sol avec eux (lumière blanche sans ombre), puis le tonnerre gronde ; plus rarement, un vrai éclair, en zigzag
## avec ses branches, tombe au loin dans le cratère : le sol s'éclaire à son pied, le claquement arrive avec le retard
## du son. Rien n'en passe par l'environnement du jeu (Surface le rend à la mine au départ). Le tonnerre ne s'entend
## que portes grandes ouvertes, et s'éteint avec le reste du dehors à la mort (OutsideAir.heard).

const GAP := Vector2(4.0, 10.0)  # entre deux éclairs (s)
const STRIKE := 0.25  # part des éclairs qui tombent vraiment
const FAR := Vector2(90.0, 230.0)  # distance du point de chute (m)
const SPREAD := 1.2  # écart à l'axe de la vue (rad) ; une fois sur trois, derrière l'abri
const SOUND := 343.0  # vitesse du son (m/s)
const BOLT := Color(2.4, 2.5, 2.9)  # éclair, au-delà du blanc

var w: MineFloor
var sky: SurfaceSky
var land: SurfaceNature
var _light := DirectionalLight3D.new()
var _next := 2.5


func _init(world: MineFloor, clouds: SurfaceSky, nature: SurfaceNature) -> void:
	w = world
	sky = clouds
	land = nature


func _ready() -> void:
	_light.rotation = Vector3(-1.1, 0.5, 0)
	_light.light_color = Color(0.85, 0.9, 1.0)
	_light.light_energy = 0.0
	_light.light_cull_mask = Surface.OUTSIDE
	_light.shadow_enabled = false
	_light.light_volumetric_fog_energy = 0.0
	add_child(_light)


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = randf_range(GAP.x, GAP.y)
	if randf() < STRIKE:
		_strike()
	else:
		_flash(randf_range(0.45, 0.9))
		_thunder("synth_thunder_far", randf_range(1.0, 3.0), -10.0)


## Éclair dans les nuages : deux ou trois à-coups, puis tout retombe.
func _flash(power: float) -> void:
	var t := create_tween()
	for k in randi_range(2, 3):
		t.tween_callback(_glow.bind(power * randf_range(0.6, 1.0)))
		t.tween_interval(randf_range(0.04, 0.09))
		t.tween_callback(_glow.bind(power * 0.12))
		t.tween_interval(randf_range(0.05, 0.14))
	t.tween_method(_glow, power * 0.4, 0.0, 0.5)


func _glow(k: float) -> void:
	_light.light_energy = k * 1.8
	sky.flash(k)


func _thunder(id: String, delay: float, db: float) -> void:
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_callback(func():
		var k := OutsideAir.heard(get_parent())
		if k > 0.01:
			w.sfx.ui(id, db + linear_to_db(k)))


## Vrai éclair, au loin : il apparaît en entier, clignote deux fois, disparaît ; sol éclairé à son pied.
func _strike() -> void:
	var a := randf_range(-SPREAD, SPREAD) + (PI if randf() < 0.33 else 0.0)
	var r := randf_range(FAR.x, FAR.y)
	var foot := Vector3(sin(a) * r, 0, cos(a) * r)
	foot.y = land.ground(foot.x, foot.z)
	var bolt := _bolt(foot, foot.y + randf_range(SurfaceSky.HIGH[0].x, SurfaceSky.HIGH[0].y))
	add_child(bolt)
	var lamp := OmniLight3D.new()
	lamp.position = foot + Vector3.UP * 6.0
	lamp.omni_range = 70.0
	lamp.light_color = Color(0.85, 0.9, 1.0)
	lamp.light_cull_mask = Surface.OUTSIDE
	lamp.shadow_enabled = false
	add_child(lamp)
	var t := create_tween()
	for k in 3:
		t.tween_callback(func():
			bolt.visible = true
			lamp.light_energy = 8.0)
		t.tween_interval(randf_range(0.05, 0.1))
		t.tween_callback(func():
			bolt.visible = k == 2
			lamp.light_energy = 1.0)
		t.tween_interval(randf_range(0.03, 0.07))
	t.tween_interval(0.12)
	t.tween_callback(func():
		bolt.queue_free()
		lamp.queue_free())
	_flash(1.0)
	_thunder("synth_thunder", r / SOUND, -4.0)


## Éclair en zigzag de top jusqu'à foot, avec quelques branches qui s'arrêtent en l'air.
func _bolt(foot: Vector3, top: float) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true  # mêmes réglages que les nuages : shader déjà compilé au premier éclair
	mat.vertex_color_is_srgb = true
	mat.albedo_color = BOLT
	mat.disable_fog = true
	var steps := randi_range(10, 14)
	var p := Vector3(foot.x + randf_range(-12, 12), top, foot.z + randf_range(-12, 12))
	for k in steps:
		var left := steps - k
		var to := foot if left == 1 else Vector3(lerpf(p.x, foot.x, 1.0 / left) + randf_range(-4, 4), lerpf(p.y, foot.y, 1.0 / left), lerpf(p.z, foot.z, 1.0 / left) + randf_range(-4, 4))
		_segment(root, p, to, 0.9, mat)
		if left > 3 and randf() < 0.3:  # branche
			var q := to
			for b in randi_range(2, 4):
				var nq := q + Vector3(randf_range(-6, 6), -randf_range(3, 7), randf_range(-6, 6))
				_segment(root, q, nq, 0.45, mat)
				q = nq
		p = to
	return root


func _segment(root: Node3D, a: Vector3, b: Vector3, thick: float, mat: Material) -> void:
	var d := b - a
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(Vector3(thick, d.length(), thick))
	mi.material_override = mat
	mi.basis = Basis(Quaternion(Vector3.DOWN, d.normalized()))  # vers le bas : jamais à l'opposé de l'axe
	mi.position = (a + b) / 2.0
	mi.layers = Surface.OUTSIDE
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
