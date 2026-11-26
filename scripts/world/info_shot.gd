class_name InfoShot
extends TextureRect
## Image d'une carte d'information (InfoPanel) : la vue figée d'une caméra posée dans la salle (at), rendue dans un
## petit SubViewport le temps de quelques images à l'ouverture de la carte (ombres, matériaux, écrans en place), puis
## plus jamais. Les outils en main du joueur lui sont cachés (calque HIDDEN, le temps de ces images).
## green : le cratère vert vu de la cabine, dans un monde à part (Surface, SurfaceNature).

const HIDDEN := 1 << 18  # calque 19 : ce que les images ne montrent pas
const FRAMES := 4  # images rendues avant de figer (les écrans vus se mettent à jour à la deuxième)

var w: MineFloor
var _vp := SubViewport.new()
var _cam := Camera3D.new()
var _left := FRAMES
var _own := false  # monde à part : rien du joueur à cacher


## Vue de la salle : caméra en from, visant to (coordonnées globales).
static func at(world: MineFloor, from: Vector3, to: Vector3, fov := 42.0) -> InfoShot:
	var s := InfoShot.new()
	s.w = world
	s._cam.fov = fov
	s._cam.cull_mask = 0xFFFFF & ~HIDDEN
	var env: Environment = world.env.duplicate()  # petite image : sans les effets les plus chers
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	s._cam.environment = env
	s._cam.transform = Transform3D(Basis(), from).looking_at(to, Vector3.UP)
	return s


## Le cratère vert, vu depuis la cabine par la porte de l'abri : herbe, arbres, ciel bleu.
static func green(world: MineFloor) -> InfoShot:
	var s := InfoShot.new()
	s.w = world
	s._own = true
	s._vp.own_world_3d = true
	var root := Node3D.new()
	s._vp.add_child(root)
	Surface.housing(world, root)
	SurfaceNature.build(world, root, true)
	Surface.green_world(world, root)
	CelShading.outlines(world, root)
	s._cam.fov = 48.0
	var eye := Vector3(0, 1.55, Elevator.CABIN_Z + 0.2)
	s._cam.transform = Transform3D(Basis(), eye).looking_at(eye + Vector3(0.12, -0.08, 1.0), Vector3.UP)
	return s


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_vp.size = Vector2i(InfoPanel.IMAGE * 2.0)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_vp.positional_shadow_atlas_16_bits = false  # comme le rendu principal : les biais faibles des projecteurs l'exigent
	add_child(_vp)
	_vp.add_child(_cam)
	_cam.current = true
	texture = _vp.get_texture()


## Quelques images d'affilée, la première fois que la carte est à l'écran, puis l'image reste telle quelle.
func _process(_delta: float) -> void:
	if _left <= 0:
		if not _own:
			_hide_tools(false)
		set_process(false)
		return
	_left -= 1
	if not _own:
		_hide_tools(true)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _exit_tree() -> void:
	if not _own:
		_hide_tools(false)


## Outils en main (sous la caméra du joueur) : hors du champ de l'image, ou rendus à leurs calques.
func _hide_tools(on: bool) -> void:
	if not is_instance_valid(w) or not is_instance_valid(w.player):
		return
	for v in w.player.cam.find_children("*", "VisualInstance3D", true, false):
		if on and not v.has_meta("shot_layers"):
			v.set_meta("shot_layers", v.layers)
			v.layers = HIDDEN
		elif not on and v.has_meta("shot_layers"):
			v.layers = v.get_meta("shot_layers")
			v.remove_meta("shot_layers")
