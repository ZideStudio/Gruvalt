class_name Surface
extends Node3D
## Le 0, la surface, au bout d'une phase (le seul contenu de son étage) : la cabine sort de terre dans un abri de béton,
## au fond d'un cratère. Ses vitres mentent : elles montrent un cratère vert (monde à part, rendu dans un SubViewport
## au cadrage de la vue du joueur, SurfaceShaders.PORTAL) ; ce qu'il y a vraiment, entrevu par l'entrebâillement de la
## porte, est mort (SurfaceNature, ciel gris d'orage : SurfaceSky, SurfaceStorm ; cendres, brume au sol et sur les
## crêtes). À l'arrivée, selon les portes
## (SurfaceArrival) : elles forcent puis la cabine tombe jusqu'au fond de la phase suivante (ElevatorCrash), ou elles
## s'ouvrent en grand et l'air du dehors tue (OutsideAir), ou elles ne bougent plus. Sans courant aux portes, les
## vitres ne mentent plus. Rien n'y est sauvegardé : quitter avant la chute ramène au dernier étage. Le paysage est
## préparé d'avance, par tranches, dès le -1 (SurfacePrep) : ici, il n'est plus qu'accroché (_land).

const OUTSIDE := 1 << 16  # calque 17 : paysage et abri, les seuls qu'éclaire le soleil de leur monde
const AJAR := 0.07  # ouverture de la porte qui force (part de sa course) : on ne passe toujours pas
const TRIES := Vector2i(3, 5)
const ALARM := 3.2  # alarme et lumière rouge, avant la chute (s)
const HOUSING_H := Elevator.HALF.y + 0.6  # hauteur intérieure de l'abri
const LIE_FROM := -2.4  # vitres au-dessus de cette hauteur (sous le sol) : elles montrent le cratère vert
const PRIME := 4.0  # le cratère vert se rend déjà ce temps de montée plus bas (m) : à jour quand les vitres le montrent

var w: MineFloor
var _vp := SubViewport.new()
var _green := Node3D.new()  # le monde des vitres
var _cam := Camera3D.new()
var _lamp := OmniLight3D.new()  # la lampe de la cabine, recopiée dans le monde des vitres
var _portal := ShaderMaterial.new()
var _glass := {}  # vitre -> son matériau d'origine, tant qu'elle ment
var _sky := {}  # réglages de l'environnement du jeu, rendus au départ
var _left := false
var words: GlassWords  # mots des vitres, cette arrivée (SurfaceArrival)
var warming := false  # préchauffe en cours (SurfaceWarm) : elle tient la caméra des vitres
var landed := false  # paysage accroché (SurfacePrep) : avant, les vitres ne mentent pas, l'arrivée attend
var _hold: Node3D  # cratère vert préparé, pas encore accroché
var _land_root: Node3D  # vrai paysage préparé, de même

signal built


func _init(world: MineFloor) -> void:
	w = world
	process_priority = 100  # après le joueur : la caméra des vitres prend sa vue de la frame


func _ready() -> void:
	housing(w, self)
	add_child(sun(w, Color(0.75, 0.77, 0.8), 0.55))
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.size = _view_size()  # dès maintenant : redimensionné à l'arrivée, il rendrait une image vide
	add_child(_vp)
	_vp.add_child(_green)
	housing(w, _green)
	SurfaceSky.green_world(w, _green)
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
	var prep := SurfacePrep.start(w, SurfacePrep.HURRY if w.has_node(SurfacePrep.NODE) else INF)  # sans elle : d'une traite
	if prep.finished:
		_land(prep)
	else:
		prep.done.connect(_land.bind(prep), CONNECT_ONE_SHOT)


## Paysage préparé (SurfacePrep) : accroché une image après l'autre (vrai paysage, cratère vert, puis ce qui en
## dépend : sol qu'on foule, brume, orage, cendres), puis préchauffé.
func _land(prep: SurfacePrep) -> void:
	var land := prep.land
	var shape := prep.shape
	var sky := prep.land_sky
	_hold = prep.green.root
	_land_root = land.root
	prep.take()  # libérée : on n'en garde que ce qu'elle a préparé
	await get_tree().process_frame  # pas dans l'image de la dernière tranche, ni dans celle du départ
	add_child(land.root)
	await get_tree().process_frame
	_green.add_child(_hold)
	await get_tree().process_frame
	if Fuses.doors() == "wide":  # les portes s'ouvriront en grand : on pourra sortir
		SurfaceGround.solid(self, shape)
	SurfaceSky.mist(self, land)
	add_child(SurfaceStorm.new(w, sky, land))
	await get_tree().process_frame
	_ash()
	for root in [land.root, _hold]:  # graphismes changés pendant qu'il attendait hors de l'arbre
		for n in root.get_children():
			for g in n.get_groups():
				if str(g).begins_with("detail_"):
					n.visible = w.look.level() >= int(str(g).trim_prefix("detail_"))
	landed = true
	built.emit()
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


## La cabine est arrivée : la suite dépend des portes (SurfaceArrival), une fois le paysage accroché.
func arrived() -> void:
	if not landed:
		await built
	SurfaceArrival.start(self)


func _process(_delta: float) -> void:
	if _left:
		return
	var e := w.elevator
	var y := e.cabin.position.y - global_position.y
	var lies := Fuses.glass_lies()  # sans courant, ou dès la phase 3, les vitres ne mentent plus
	if is_instance_valid(words) and not Fuses.fixed():  # la phrase s'écrit : elles scintillent, puis le vrai reste
		lies = words.lying()
	_lie(landed and y > LIE_FROM and lies)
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
func draft(on: bool) -> void:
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


## Cratère vert, rendu pour les vitres (GlassWords : le halo des mots quand elles ne mentent plus).
func green() -> Texture2D:
	return _vp.get_texture()


## Monde du cratère vert (GlassWords : son image figée).
func green_world_3d() -> World3D:
	return _vp.find_world_3d()


## Départ (la chute, ou étage refait) : vitres, ciel, lumière et bouches de la cabine rendus à la mine.
func leave() -> void:
	if is_instance_valid(words):
		words.clear()
	_lie(false)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	draft(false)
	w.elevator.warn(0.0)
	_left = true
	for k in _sky:
		w.env.set(k, _sky[k])
	_sky.clear()


## Étage reconstruit sans la chute (console, sauvegarde changée).
func _exit_tree() -> void:
	for r in [_hold, _land_root]:  # parti avant de les accrocher (console)
		if is_instance_valid(r) and r.get_parent() == null:
			r.queue_free()
	if not _left and is_instance_valid(w):
		leave()
