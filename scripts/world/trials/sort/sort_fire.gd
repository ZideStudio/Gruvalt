class_name SortFire
extends Node3D
## Brasero du tri des déchets (SortStation) : un bac en fer sur pieds, des braises, des flammes en petits cubes
## (jaune, orange, rouge) et une fumée grise qui monte, une lumière orange qui vacille et son crépitement en boucle.
## burst : une pépite jetée au feu (gerbe d'étincelles, bouffée de fumée, flamme qui s'emballe). Au poste d'un autre
## joueur (remote, tri en rond) : sans crépitement, sa lumière en graphismes hauts seulement, son plus bas.

const SIZE := Vector3(0.7, 0.55, 0.55)  # bac (m)
const GLOW := Color(1.0, 0.5, 0.12)
const FLARE := 0.6  # flamme qui s'emballe après une pépite (s)

var w: MineFloor
var _flames := CPUParticles3D.new()
var _smoke := CPUParticles3D.new()
var _sparks := CPUParticles3D.new()
var _light := OmniLight3D.new()
var _crackle: AudioStreamPlayer3D
var _t := 0.0
var _flare := 0.0
var _quiet := 0.0  # dB de moins (poste d'un autre)


func build(world: MineFloor, remote := false) -> void:
	w = world
	_quiet = SortStation.REMOTE_DB if remote else 0.0
	var iron := w.surface("iron", Color(0.3, 0.27, 0.25))
	var h := SIZE.y
	for s in [-1.0, 1.0]:  # parois du bac
		w.box(self, Vector3(0.05, h, SIZE.z), Vector3(s * SIZE.x / 2.0, h / 2.0 + 0.1, 0.0), iron)
		w.box(self, Vector3(SIZE.x, h, 0.05), Vector3(0.0, h / 2.0 + 0.1, s * SIZE.z / 2.0), iron)
		for z in [-1.0, 1.0]:
			w.box(self, Vector3(0.06, 0.12, 0.06), Vector3(s * (SIZE.x / 2.0 - 0.05), 0.06, z * (SIZE.z / 2.0 - 0.05)), iron)
	var embers := MeshInstance3D.new()
	embers.mesh = Shapes.box(Vector3(SIZE.x - 0.08, 0.08, SIZE.z - 0.08))
	embers.material_override = w.material(Color(0.9, 0.3, 0.05), true)
	embers.position = Vector3(0.0, 0.45, 0.0)
	add_child(embers)
	_particles(_flames, 0.07, 26, 0.7, [Color(1.0, 0.92, 0.35), Color(1.0, 0.55, 0.1), Color(0.75, 0.12, 0.04)])
	_flames.emission_box_extents = Vector3(SIZE.x / 2.0 - 0.1, 0.02, SIZE.z / 2.0 - 0.1)
	_flames.direction = Vector3.UP
	_flames.spread = 12.0
	_flames.gravity = Vector3(0.0, 1.2, 0.0)
	_flames.initial_velocity_min = 0.4
	_flames.initial_velocity_max = 0.9
	_flames.position.y = 0.5
	_particles(_smoke, 0.13, 14, 2.6, [Color(0.3, 0.3, 0.31), Color(0.5, 0.5, 0.52), Color(0.62, 0.62, 0.64)])
	_smoke.emission_box_extents = Vector3(0.15, 0.02, 0.12)
	_smoke.direction = Vector3.UP
	_smoke.spread = 10.0
	_smoke.gravity = Vector3(0.05, 0.25, 0.0)
	_smoke.initial_velocity_min = 0.5
	_smoke.initial_velocity_max = 0.8
	_smoke.position.y = 0.9
	_particles(_sparks, 0.035, 30, 0.8, [Color(1.0, 0.95, 0.6), Color(1.0, 0.6, 0.15), Color(0.8, 0.2, 0.05)])
	_sparks.one_shot = true
	_sparks.explosiveness = 0.9
	_sparks.emitting = false
	_sparks.direction = Vector3.UP
	_sparks.spread = 50.0
	_sparks.gravity = Vector3(0.0, -4.0, 0.0)
	_sparks.initial_velocity_min = 1.5
	_sparks.initial_velocity_max = 3.0
	_sparks.position.y = 0.6
	_light.light_color = GLOW
	_light.omni_range = 3.0
	_light.light_cull_mask = MineFloor.ROOM_LIGHTS
	_light.position.y = 1.0
	add_child(_light)
	if remote:
		w.look.detail(_light, 2)
	else:
		_crackle = w.sfx.loop("synth_fire", global_position + Vector3.UP * 0.6, -10.0)


## Une pépite tombe dans le feu.
func burst() -> void:
	_sparks.restart()
	_flare = FLARE
	w.sfx.at("synth_burn", global_position + Vector3.UP * 0.6, -4.0 + _quiet)


## Plus de crépitement (fin de l'épreuve : le brasero attend le noir pour disparaître).
func hush() -> void:
	w.sfx.stop_loop(_crackle)
	_crackle = null


func _process(delta: float) -> void:
	_t += delta
	_flare = maxf(_flare - delta, 0.0)
	var k := _flare / FLARE
	_light.light_energy = 1.3 + 0.25 * sin(_t * 13.0) + 0.15 * sin(_t * 31.0) + 1.5 * k
	_flames.speed_scale = 1.0 + 1.5 * k


## Cubes de couleur (vertex : dégradé ramp sur leur vie) qui rapetissent en fin de vie.
func _particles(p: CPUParticles3D, side: float, amount: int, life: float, ramp: Array) -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := w.cube(side).duplicate() as BoxMesh
	mesh.material = m
	p.mesh = mesh
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.1))
	p.scale_amount_curve = curve
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray(ramp)
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


func _exit_tree() -> void:
	if w:
		w.sfx.stop_loop(_crackle)
