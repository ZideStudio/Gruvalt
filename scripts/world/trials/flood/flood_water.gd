class_name FloodWater
extends MeshInstance3D
## L'eau de l'inondation : un seul plan plat de toute la salle, à la hauteur level (coordonnées de l'étage), habillé
## par WaterShader au palier des graphismes (ArtStyle.QUALITY, « water »), changé sur place quand le réglage change.
## Haut et épique : une sonde de réflexion capturée une seule fois donne un léger reflet de la salle. Chaque chute
## (impact) fait un rond qui s'étend ; en épique, des éclaboussures. Les blocs qui sortent de l'eau la font mousser.

const BELOW := -0.3  # sous le sol : invisible (et déjà compilée) avant de monter
const RIPPLES := 8
const BLOCKS := 32

var w: MineFloor
var level := BELOW
var tier := -1
var _half := 10.0
var _now := 0.0
var _ripples := PackedVector4Array()
var _next := 0
var _probe: ReflectionProbe
var _poll := 0.0
var _blocks := []  # derniers centres passés (set_blocks), rendus au nouveau matériau d'un autre palier


func setup(world: MineFloor, half: float) -> void:
	w = world
	_half = half
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * half * 2.0
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ripples.resize(RIPPLES)
	position = Vector3(0.0, level, 0.0)
	_retier()


## Palier des graphismes : le matériau (et la sonde) suivent.
func _retier() -> void:
	var t: int = ArtStyle.QUALITY[maxi(w.look.level() - 1, 0)].get("water", 0)
	if t == tier:
		return
	tier = t
	var m := ShaderMaterial.new()
	m.shader = WaterShader.shader(t)
	var c := w.level.global_position
	m.set_shader_parameter("center", Vector2(c.x, c.z))
	m.set_shader_parameter("half_size", _half)
	m.set_shader_parameter("block_half", FloodTrial.SLAB / 2.0)
	material_override = m
	if not _blocks.is_empty():
		set_blocks(_blocks)
	if t >= 1 and _probe == null:
		_probe = ReflectionProbe.new()
		_probe.size = Vector3(_half * 2.0, MineFloor.HEIGHT, _half * 2.0)
		_probe.interior = true
		_probe.box_projection = true
		_probe.update_mode = ReflectionProbe.UPDATE_ONCE
		_probe.intensity = 0.6
		_probe.cull_mask = MineFloor.ROOM_LIGHTS
		get_parent().add_child(_probe)
		_probe.position = Vector3(0.0, MineFloor.HEIGHT / 2.0, 0.0)
	elif t == 0 and _probe:
		_probe.queue_free()
		_probe = null


## Un bloc tombe dans l'eau en p (monde) : rond, éclaboussure (épique), bruit.
func impact(p: Vector3) -> void:
	_ripples[_next] = Vector4(p.x, p.z, _now, 0.35)
	_next = (_next + 1) % RIPPLES
	w.sfx.at("synth_splash", p, -4.0, 0.1)
	if tier < 2:
		return
	var s := CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.05
	drop.height = 0.1
	drop.radial_segments = 6
	drop.rings = 3
	s.mesh = drop
	s.material_override = w.material(Color(0.7, 0.85, 0.9), true)
	s.one_shot = true
	s.explosiveness = 0.9
	s.amount = 18
	s.lifetime = 0.9
	s.direction = Vector3.UP
	s.spread = 35.0
	s.initial_velocity_min = 2.5
	s.initial_velocity_max = 4.5
	s.gravity = Vector3(0.0, -9.8, 0.0)
	get_parent().add_child(s)
	s.global_position = p
	s.emitting = true
	get_tree().create_timer(1.4).timeout.connect(s.queue_free)


## Les dalles posées (centres, monde) : l'écume cerne celles que la surface traverse (_foam), pas celles enfouies.
func set_blocks(centers: Array) -> void:
	_blocks = centers
	_foam()


func _foam() -> void:
	var y := global_position.y
	var half := MineFloor.CELL / 2.0
	var list := PackedVector2Array()
	for c in _blocks:
		if list.size() < BLOCKS and c.y - half - 0.02 < y and c.y + half + 0.02 > y:
			list.append(Vector2(c.x, c.z))
	var n := list.size()
	while list.size() < BLOCKS:
		list.append(Vector2(1e6, 1e6))
	var m := material_override as ShaderMaterial
	m.set_shader_parameter("blocks", list)
	m.set_shader_parameter("block_count", n)


func _process(delta: float) -> void:
	_now += delta
	if not is_equal_approx(position.y, level):
		position.y = level  # toujours dessinée : sous le sol, cachée, ses shaders se compilent dès le début
		_foam()
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.5
		_retier()
	var m := material_override as ShaderMaterial
	m.set_shader_parameter("now", _now)
	m.set_shader_parameter("ripples", _ripples)


func _exit_tree() -> void:
	if _probe and is_instance_valid(_probe):
		_probe.queue_free()
