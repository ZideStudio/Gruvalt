class_name BossView
extends TextureRect
## Le boss en 3D pour le grand écran (BoardFreeze) : le vrai bloc d'un boss (roche, pépites noires de BossNubs, visage
## fâché de BossFace sur sa face avant), dans un petit monde à part (SubViewport à fond transparent), éclairé de
## devant et d'en haut (de dos aussi, on le voit bien) et cerné comme le reste. turn (0 : de dos, 1 : de face) le
## fait pivoter ; fâché, il tremble sous une lueur rouge.
## Rendu seulement le temps que la page est à l'écran : il meurt avec elle.

const PX := Vector2i(360, 360)
const SIDE := 4.5  # côté du bloc (m), celui du premier boss
const NUBS := 9  # emplacements rouges par face (restent noirs ici)
const RED := Color(1.0, 0.12, 0.08)

var _vp := SubViewport.new()
var _pivot := Node3D.new()
var _nubs := BossNubs.new()
var _glare := OmniLight3D.new()  # lueur rouge quand il regarde
var _shake := 0.0


static func make(w: MineFloor) -> BossView:
	var v := BossView.new()
	var vp := v._vp
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = PX
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	v.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.7)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.65, PI + 0.35, 0)  # de devant, d'en haut et un peu de côté : le relief des pépites ressort
	sun.light_energy = 1.4
	vp.add_child(sun)
	v._glare.light_color = RED
	v._glare.omni_range = SIDE * 2.5
	v._glare.light_energy = 0.0
	v._glare.position = Vector3(0, SIDE * 0.6, -SIDE * 1.4)
	vp.add_child(v._glare)
	var cam := Camera3D.new()
	cam.fov = 32.0
	cam.transform = Transform3D(Basis(), Vector3(0, SIDE * 0.62, -SIDE * 2.35)).looking_at(Vector3(0, SIDE * 0.48, 0), Vector3.UP)
	vp.add_child(cam)
	vp.add_child(v._pivot)
	var rock := MeshInstance3D.new()
	rock.mesh = w.cube(SIDE)
	rock.material_override = w.surface("rock", MineFloor.GREY)
	rock.set_instance_shader_parameter("seed", Vector3(randf(), randf(), randf()) * 50.0)
	rock.set_instance_shader_parameter("tone", BossBlock.TONE)
	rock.position.y = SIDE / 2.0
	v._pivot.add_child(rock)
	v._pivot.add_child(v._nubs)
	v._nubs.setup(w, SIDE, NUBS)
	v.angry(0.4)
	CelShading.outlines(w, vp)
	v.texture = vp.get_texture()
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


## Visage fâché sur la face avant ; grow (0 à 1) : de plus en plus.
func angry(grow: float) -> void:
	_nubs.face_on(BossNubs.FRONT, BossFace.ANGRY, grow)


## turn : 0 de dos, 1 de face ; glare : lueur rouge (0 à 1) ; shake : il tremble (repéré).
func pose(turn: float, glare: float, shake: bool) -> void:
	_pivot.rotation.y = PI * (1.0 - turn)
	_glare.light_energy = glare * 2.5
	_shake = 1.0 if shake else maxf(_shake - 0.1, 0.0)
	_pivot.position.x = randf_range(-1.0, 1.0) * SIDE * 0.015 * _shake
