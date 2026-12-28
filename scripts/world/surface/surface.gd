class_name Surface
extends Node3D
## Le 0, la surface, au bout d'une phase (le seul contenu de son étage) : la cabine sort de terre dans un abri de béton,
## au fond d'un cratère. Ses vitres mentent : elles montrent un cratère vert (monde à part, rendu dans un SubViewport
## au cadrage de la vue du joueur, SurfaceShaders.PORTAL) ; ce qu'il y a vraiment, entrevu par l'entrebâillement de la
## porte, est mort (SurfaceNature, ciel gris, cendres, brume au sol et sur les crêtes). À l'arrivée, la porte vitrée force, à peine entrouverte (on ne
## passe pas), trois à cinq fois, lumière rouge et orange et bouches d'aspiration en marche dès la première ; puis
## l'alarme sonne, la lumière clignote en rouge, et la cabine tombe jusqu'au fond
## de la phase suivante (ElevatorCrash). Rien n'y est sauvegardé : quitter avant la chute ramène au dernier étage.

const OUTSIDE := 1 << 16  # calque 17 : paysage et abri, les seuls qu'éclaire le soleil de leur monde
const AJAR := 0.07  # ouverture de la porte qui force (part de sa course) : on ne passe toujours pas
const TRIES := Vector2i(3, 5)
const ALARM := 3.2  # alarme et lumière rouge, avant la chute (s)
const HOUSING_H := Elevator.HALF.y + 0.6  # hauteur intérieure de l'abri
const LIE_FROM := -2.4  # vitres au-dessus de cette hauteur (sous le sol) : elles montrent le cratère vert
const PRIME := 4.0  # le cratère vert se rend déjà ce temps de montée plus bas (m) : à jour quand les vitres le montrent
const MIST_SEED := 77
const GROUND_MIST := 36  # nappes au ras du sol, dans le fond
const RIM_MIST := 26  # bancs le long de la crête d'en face

var w: MineFloor
var _vp := SubViewport.new()
var _green := Node3D.new()  # le monde des vitres
var _cam := Camera3D.new()
var _lamp := OmniLight3D.new()  # la lampe de la cabine, recopiée dans le monde des vitres
var _portal := ShaderMaterial.new()
var _glass := {}  # vitre -> son matériau d'origine, tant qu'elle ment
var _sky := {}  # réglages de l'environnement du jeu, rendus au départ
var _steps := []  # arrivée : [attente (s), Callable] restants
var _t := 0.0
var _left := false
var warming := false  # préchauffe en cours (SurfaceWarm) : elle tient la caméra des vitres


func _init(world: MineFloor) -> void:
	w = world
	process_priority = 100  # après le joueur : la caméra des vitres prend sa vue de la frame


func _ready() -> void:
	housing(w, self)
	var land := SurfaceNature.build(w, self, false)
	add_child(sun(w, Color(0.75, 0.77, 0.8), 0.55))
	_ash()
	_mist(land)
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.size = _view_size()  # dès maintenant : redimensionné à l'arrivée, il rendrait une image vide
	add_child(_vp)
	_vp.add_child(_green)
	housing(w, _green)
	SurfaceNature.build(w, _green, true)
	green_world(w, _green)
	_green.add_child(_cam)
	_cam.current = true
	_lamp.omni_range = w.elevator.lamp.omni_range
	_green.add_child(_lamp)
	CelShading.outlines(w, _green)
	var sh := Shader.new()
	sh.code = SurfaceShaders.PORTAL
	_portal.shader = sh
	_portal.set_shader_parameter("view", _vp.get_texture())
	weather()
	SurfaceWarm.start(self)  # tout compilé pendant la montée, pas à l'arrivée


## L'abri : murs de côté et de fond, toit débordant, encadrement de porte, seuil ; sous le sol, le mur de la gaine
## devant la cabine qui monte (hors du calque OUTSIDE : le soleil ne l'éclaire pas).
static func housing(world: MineFloor, parent: Node3D) -> void:
	var concrete := world.surface("wall", Color(0.3, 0.29, 0.28))
	var x := Elevator.SHAFT_X + 0.125
	var back := Elevator.CABIN_Z - Elevator.HALF.z - 0.05
	var h := HOUSING_H
	var jamb := x + 0.125 - Elevator.LANDING_W / 2
	var parts: Array[Node3D] = []
	for s in [-1, 1]:
		parts.append(world.box(parent, Vector3(0.25, h, 0.25 - back), Vector3(s * x, h / 2, (back - 0.25) / 2), concrete))
		parts.append(world.box(parent, Vector3(jamb, h, 0.5), Vector3(s * (Elevator.LANDING_W / 2 + jamb / 2), h / 2, -0.25), concrete))
	parts.append(world.box(parent, Vector3(x * 2 + 0.25, h, 0.25), Vector3(0, h / 2, back - 0.125), concrete))
	parts.append(world.box(parent, Vector3(x * 2 + 1.0, 0.35, 1.2 - back), Vector3(0.05, h + 0.17, (back + 0.4) / 2), concrete))
	var lintel := h - Elevator.DOOR_H - 0.15
	parts.append(world.box(parent, Vector3(Elevator.LANDING_W, lintel, 0.5), Vector3(0, h - lintel / 2, -0.25), concrete))
	parts.append(world.box(parent, Vector3(Elevator.LANDING_W + 1.4, 0.25, 1.8), Vector3(0, -0.125, 0.9), world.surface("floor", Color(0.4, 0.39, 0.37))))
	# Mur de la gaine sous le sol, devant la cabine qui arrive : jusqu'au haut de l'étage de maintenance du dernier
	# étage, pas plus bas (mêmes faces que son mur : elles se disputeraient l'écran).
	var last := int(Economy.data.last_floor)
	var under := Shaft.floor_y(last + 1) - Shaft.floor_y(last) - Shaft.roof(last) - 0.01
	world.box(parent, Vector3(x * 2 + 0.25, under, 0.5), Vector3(0, -under / 2 - 0.01, -0.25), concrete)
	# Seuil d'acier, de la cabine au seuil de béton, sans collision : par la vitre, on y voit l'ascenseur, pas le sol.
	var sill := MeshInstance3D.new()
	sill.mesh = Shapes.box(Vector3(Elevator.LANDING_W, 0.06, 0.56))
	sill.material_override = world.surface("plate", Color(0.4, 0.41, 0.42))
	sill.position = Vector3(0, -0.035, -0.27)
	sill.layers = OUTSIDE
	parent.add_child(sill)
	for p in parts:
		for v in p.find_children("*", "VisualInstance3D", true, false):
			v.layers = OUTSIDE


## Soleil d'un monde, haut et dans le dos de la cabine : n'éclaire que le calque OUTSIDE ; ombre en épique.
static func sun(world: MineFloor, c: Color, energy: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.75, 3.6, 0)
	light.light_color = c
	light.light_energy = energy
	light.light_cull_mask = OUTSIDE
	light.light_volumetric_fog_energy = 0.0
	light.directional_shadow_max_distance = 80.0
	world.look.shadow(light)
	return light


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
	parent.add_child(sun(world, Color(1.0, 0.95, 0.85), 1.25))


## Cendres qui tombent lentement devant l'abri (le vrai paysage).
func _ash() -> void:
	var p := CPUParticles3D.new()
	p.mesh = w.cube(0.035)
	p.material_override = w.material(Color(0.55, 0.53, 0.5))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 220
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18, 0.5, 14)
	p.position = Vector3(0, 9, 14)
	p.direction = Vector3(0.3, -1, 0.1)
	p.spread = 25.0
	p.gravity = Vector3(0.15, -0.35, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.6
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.layers = OUTSIDE
	add_child(p)
	w.look.detail(p, 1)


## Brume du vrai paysage seulement (pas dans le monde des vitres) : nappes basses dans le fond du cratère, bancs plus
## épais en haut de la crête d'en face.
func _mist(land: SurfaceNature) -> void:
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
			var a := rng.randf_range(-1.2, 1.2)
			var r := rng.randf_range(7.0, 110.0)
			p = Vector3(sin(a) * r, 0, cos(a) * r)
			size = Vector2(rng.randf_range(10, 20), rng.randf_range(2.2, 3.6))
			p.y = land.height(p.x, p.z) + size.y * 0.3
		else:
			var x := lerpf(-300.0, 300.0, (k - GROUND_MIST + rng.randf()) / RIM_MIST)
			var z := SurfaceNature.CENTER.y + SurfaceNature.BASIN.y + SurfaceNature.SLOPE * rng.randf_range(0.75, 1.05)
			size = Vector2(rng.randf_range(45, 80), rng.randf_range(12, 20))
			p = Vector3(x, land.height(x, z) + size.y * rng.randf_range(0.1, 0.35), z)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.position = p
		mi.scale = Vector3(size.x, size.y, 1.0)
		mi.extra_cull_margin = size.x  # tourné vers la caméra : il sort de sa boîte
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = OUTSIDE
		mi.set_instance_shader_parameter("seed", rng.randf() * 10.0)
		mi.set_instance_shader_parameter("opacity", rng.randf_range(0.35, 0.6) if k < GROUND_MIST else rng.randf_range(0.55, 0.85))
		add_child(mi)


## Ciel du vrai paysage, dans l'environnement du jeu : gris, brume de poussière ; rappelé par ArtStyle.apply, qui
## remet celui de la mine.
func weather() -> void:
	if _left:
		return
	var env := w.env
	if _sky.is_empty():
		for k in ["background_mode", "background_color", "fog_light_color", "fog_density", "volumetric_fog_density",
				"ambient_light_color", "ambient_light_energy"]:
			_sky[k] = env.get(k)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.36, 0.34, 0.32)
	env.fog_light_color = Color(0.4, 0.38, 0.36)
	env.fog_density = 0.012
	env.volumetric_fog_density = 0.008
	env.ambient_light_color = Color(0.6, 0.58, 0.56)
	env.ambient_light_energy = 0.5


## La cabine est arrivée : la porte force, l'alarme, puis la chute.
func arrived() -> void:
	var e := w.elevator
	e.riding = true  # le pavé ne répond plus
	e._say(tr("DOORS_JAMMED"), 999.0)
	_steps = [[Elevator.BELL, Callable()]]
	for k in randi_range(TRIES.x, TRIES.y):
		_steps.append([randf_range(0.4, 0.9), _ajar.bind(true)])
		_steps.append([randf_range(0.5, 0.9), _ajar.bind(false)])
	_steps.append([randf_range(0.8, 1.2), _alarm])
	_steps.append([ALARM, _fall])


func _ajar(open: bool) -> void:
	var e := w.elevator
	if open and not e.warning():  # dès la première poussée : lumière rouge et orange, bouches qui aspirent dehors
		e.warn(99.0)
		_draft(true)
	e._set_doors(AJAR if open else 0.0, 0.35 if open else 0.25)
	if open:
		e.sound.stuck()
		w.sfx.at("doors", e.cabin.global_position + Vector3(0, 1.2, Elevator.HALF.z), -14.0, 0.15)


func _alarm() -> void:
	var e := w.elevator
	e.alarm(99.0)
	e._say(tr("ELEVATOR_FAILURE"), 999.0)
	w.sfx.at("alarm", e.cabin.global_position + Vector3.UP * 2.0, -2.0)
	w.player.shake(0.3)


func _fall() -> void:
	leave()
	ElevatorCrash.start(w)


func _process(delta: float) -> void:
	if not _steps.is_empty():
		_t += delta
		if _t >= _steps[0][0]:
			_t = 0.0
			var step: Array = _steps.pop_front()
			if step[1].is_valid():
				step[1].call()
	if _left:
		return
	var e := w.elevator
	var y := e.cabin.position.y - global_position.y
	_lie(y > LIE_FROM)
	var live := y > LIE_FROM - PRIME or not _glass.is_empty()
	if not warming:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
	var size := _view_size()
	if _vp.size != size:
		_vp.size = size
	if not live or warming:
		return
	var cam := w.player.cam
	_cam.global_transform = global_transform.affine_inverse() * cam.global_transform
	_cam.fov = cam.fov
	_cam.near = cam.near
	_cam.h_offset = cam.h_offset
	_cam.v_offset = cam.v_offset
	_lamp.position = to_local(e.lamp.global_position)
	_lamp.light_color = e.lamp.light_color
	_lamp.light_energy = e.lamp.light_energy


## Taille du rendu du cratère vert : celle du rendu 3D du jeu (réduit, ArtStyle.QUALITY).
func _view_size() -> Vector2i:
	var root := get_tree().root
	return Vector2i((Vector2(root.size) * root.scaling_3d_scale).max(Vector2.ONE))


## Bouches d'aspiration du bas de la cabine (CabinPurge) : elles aspirent l'air du dehors, porte forcée.
func _draft(on: bool) -> void:
	for v in w.elevator.purge.vents:
		v.emitting = on


## Vitres qui mentent (on) : elles prennent l'image du cratère vert, rendu un peu avant et tant qu'elles la montrent.
func _lie(on: bool) -> void:
	if on != _glass.is_empty():
		return
	for g in w.elevator.glass:
		var mi := g.get_child(0) as MeshInstance3D
		if on:
			_glass[mi] = mi.material_override
			mi.material_override = _portal
		elif is_instance_valid(mi):
			mi.material_override = _glass[mi]
	if not on:
		_glass.clear()


## Départ (la chute, ou étage refait) : vitres, ciel, lumière et bouches de la cabine rendus à la mine.
func leave() -> void:
	_lie(false)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_draft(false)
	w.elevator.warn(0.0)
	_left = true
	for k in _sky:
		w.env.set(k, _sky[k])
	_sky.clear()


## Étage reconstruit sans la chute (console, sauvegarde changée).
func _exit_tree() -> void:
	if not _left and is_instance_valid(w):
		leave()
