class_name SurfaceSky
extends Node3D
## Ciel du 0 (Surface) : nuages ronds, des boules aplaties en amas (bosses plus hautes au milieu), qui dérivent
## lentement. Dans le cratère vert des vitres, blancs et épars, hauts ; dans le vrai paysage, gris d'orage, bas et
## serrés, illuminés par les éclairs (SurfaceStorm : flash). Sans ombrage ni brouillard : nets au-dessus de la crête.
## Aussi la brume du vrai paysage (mist), tout autour.

const SEED := 4242
const CLOUDS := [70, 30]  # amas : vrai paysage, cratère vert
const SPAN := Rect2(-420, -220, 840, 640)  # x, z où ils passent
const HIGH := [Vector2(50, 80), Vector2(85, 135)]  # hauteur (m)
const SIZE := [Vector2(45, 95), Vector2(30, 70)]  # largeur d'un amas (m)
const DRIFT := Vector3(0.8, 0, 0.3)  # m/s
const MIST_SEED := 77
const GROUND_MIST := 56  # nappes au ras du sol, dans le fond, tout autour
const RIM_MIST := 44  # bancs le long des crêtes, devant et derrière l'abri

var material := StandardMaterial3D.new()


## Nuages de ce monde (green : le cratère vert), dans parent.
static func build(parent: Node3D, green: bool) -> SurfaceSky:
	var s := SurfaceSky.new()
	var m := s.material
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.disable_fog = true
	var g := 1 if green else 0
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + g
	var items := []
	for k in CLOUDS[g]:
		var size := rng.randf_range(SIZE[g].x, SIZE[g].y)
		var c := Vector3(rng.randf_range(SPAN.position.x, SPAN.end.x), rng.randf_range(HIGH[g].x, HIGH[g].y), rng.randf_range(SPAN.position.y, SPAN.end.y))
		for b in rng.randi_range(7, 12):  # boules de l'amas : plus hautes au milieu, les plus hautes plus claires
			var off := Vector2(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.3, 0.3))
			var mid := 1.0 - off.length() * 1.6
			var up := clampf(mid * rng.randf_range(0.6, 1.0), 0.0, 1.0)
			var dim := Vector3(rng.randf_range(0.28, 0.5), rng.randf_range(0.14, 0.24), rng.randf_range(0.24, 0.42)) * size * (0.7 + 0.5 * maxf(mid, 0.0))
			var at := c + Vector3(off.x * size, up * size * 0.1, off.y * size)
			var tint := Color(0.8, 0.84, 0.9).lerp(Color.WHITE, up) if green else Color(0.035, 0.034, 0.033).lerp(Color(0.1, 0.095, 0.09), up)  # noirs
			items.append([Transform3D(Basis.from_scale(dim), at), tint])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 7
	mm.mesh = ball
	mm.instance_count = items.size()
	for k in items.size():
		mm.set_instance_transform(k, items[k][0])
		mm.set_instance_color(k, items[k][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.layers = Surface.OUTSIDE
	s.add_child(mmi)
	parent.add_child(s)
	return s


## Le monde des vitres : ciel bleu, soleil chaud, brume légère au loin. Sans étalonnage : celui du jeu passe ensuite
## sur la vitre, comme sur le reste de l'image. Repris par l'image de la phase suivante (InfoShot.green).
static func green_world(world: MineFloor, parent: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.45, 0.85)
	sky_mat.sky_horizon_color = Color(0.68, 0.8, 0.93)
	sky_mat.ground_horizon_color = Color(0.68, 0.8, 0.93)
	sky_mat.ground_bottom_color = Color(0.3, 0.38, 0.26)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.8, 0.92)
	env.fog_density = 0.003
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	parent.add_child(Surface.sun(world, Color(1.0, 0.95, 0.85), 1.25))


## Éclair (SurfaceStorm) : 0, la couleur du nuage ; au-delà, illuminé d'autant.
func flash(k: float) -> void:
	var v := 1.0 + k * 6.0  # nuages noirs : il en faut plus pour qu'ils blanchissent
	material.albedo_color = Color(v, v, v * (1.0 + 0.05 * k))


func _process(delta: float) -> void:
	position += DRIFT * delta


## Brume du vrai paysage seulement (pas dans le monde des vitres) : nappes basses dans le fond du cratère, bancs plus
## épais en haut de la crête d'en face.
static func mist(parent: Node3D, land: SurfaceNature) -> void:
	var sh := Shader.new()
	sh.code = SurfaceShaders.MIST
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var quad := QuadMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = MIST_SEED
	for k in GROUND_MIST + RIM_MIST:
		var p: Vector3
		var size: Vector2
		if k < GROUND_MIST:
			var a := rng.randf_range(-PI, PI)
			var r := rng.randf_range(7.0, 110.0)
			p = Vector3(sin(a) * r, 0, cos(a) * r)
			size = Vector2(rng.randf_range(10, 20), rng.randf_range(2.2, 3.6))
			p.y = land.height(p.x, p.z) + size.y * 0.3
		else:
			var i := k - GROUND_MIST
			var x := lerpf(-300.0, 300.0, (floorf(i / 2.0) + rng.randf()) / (RIM_MIST / 2.0))
			var side := 1.0 if i % 2 == 0 else -1.0  # crête d'en face, puis celle de derrière l'abri
			var z := SurfaceNature.CENTER.y + side * (SurfaceNature.BASIN.y + SurfaceNature.SLOPE * rng.randf_range(0.75, 1.05))
			size = Vector2(rng.randf_range(45, 80), rng.randf_range(12, 20))
			p = Vector3(x, land.height(x, z) + size.y * rng.randf_range(0.1, 0.35), z)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.position = p
		mi.scale = Vector3(size.x, size.y, 1.0)
		mi.extra_cull_margin = size.x  # tourné vers la caméra : il sort de sa boîte
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = Surface.OUTSIDE
		mi.set_instance_shader_parameter("seed", rng.randf() * 10.0)
		mi.set_instance_shader_parameter("opacity", rng.randf_range(0.35, 0.6) if k < GROUND_MIST else rng.randf_range(0.55, 0.85))
		parent.add_child(mi)
