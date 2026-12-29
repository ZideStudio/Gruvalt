class_name InfoShot
extends TextureRect
## Image d'une carte d'information (InfoPanel) : la vue figée d'une caméra posée dans la salle (at), rendue dans un
## petit SubViewport le temps de quelques images à l'ouverture de la carte (ombres, matériaux, écrans en place), puis
## plus jamais. Les outils en main du joueur lui sont cachés (calque HIDDEN, le temps de ces images).
## green : le cratère vert vu de la cabine, dans un monde à part (Surface, SurfaceNature) ; scene : tout autre monde à
## part (fonds des modes de jeu, ModeShots ; écran de fin, EndViews ; on_ready le bâtit une fois dans l'arbre, pour les
## constructeurs qui le demandent). fit : l'image prend les proportions du contrôle (sinon celles d'InfoPanel). keep :
## l'image figée est gardée sous cette clé pour la session (still) et le monde à part libéré.

const HIDDEN := 1 << 18  # calque 19 : ce que les images ne montrent pas
const FRAMES := 4  # images rendues avant de figer (les écrans vus se mettent à jour à la deuxième)

var w: MineFloor
var _vp := SubViewport.new()
var _cam := Camera3D.new()
var _left := FRAMES
var _own := false  # monde à part : rien du joueur à cacher
var fit := false
var sharp := 2.0  # fit : pixels rendus par pixel de l'interface (plus : contours plus fins, nette en plein écran)
var keep := ""
var on_ready: Callable

static var _kept := {}  # clé -> image figée


## Image figée gardée sous key (keep), prête à poser à la place de la vue ; null si elle n'a pas encore été rendue.
static func still(key: String) -> TextureRect:
	if not _kept.has(key):
		return null
	var t := TextureRect.new()
	t.texture = _kept[key]
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Vue de la salle : caméra en from, visant to (coordonnées globales).
static func at(world: MineFloor, from: Vector3, to: Vector3, fov := 42.0) -> InfoShot:
	var s := InfoShot.new()
	s.w = world
	s._cam.fov = fov
	s._cam.cull_mask = 0xFFFFF & ~HIDDEN
	s._cam.environment = _env(world)
	s._cam.transform = Transform3D(Basis(), from).looking_at(to, Vector3.UP)
	return s


## Monde à part bâti sous root (contours de la DA ajoutés), vu de from vers to, sous l'environnement du jeu.
static func scene(world: MineFloor, root: Node3D, from: Vector3, to: Vector3, fov := 42.0) -> InfoShot:
	var s := InfoShot.new()
	s.w = world
	s._own = true
	s._vp.own_world_3d = true
	s._vp.add_child(root)
	CelShading.outlines(world, root)
	s._cam.fov = fov
	s._cam.environment = _env(world)
	s._cam.transform = Transform3D(Basis(), from).looking_at(to, Vector3.UP)
	return s


## Petite image : l'environnement du jeu, sans ses effets les plus chers.
static func _env(world: MineFloor) -> Environment:
	var env: Environment = world.env.duplicate()
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	return env


func env() -> Environment:
	return _cam.environment


## Le cratère vert, vu depuis la cabine par la porte de l'abri : herbe, arbres, ciel bleu.
static func green(world: MineFloor) -> InfoShot:
	var s := InfoShot.new()
	s.w = world
	s._own = true
	s._vp.own_world_3d = true
	var root := Node3D.new()
	s._vp.add_child(root)
	Surface.housing(world, root)
	SurfaceNature.build.call(world, root, true)  # d'une traite : rien n'y attend
	SurfaceSky.green_world(world, root)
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
	if on_ready.is_valid():
		on_ready.call()


## Quelques images d'affilée, la première fois que la carte est à l'écran, puis l'image reste telle quelle.
func _process(_delta: float) -> void:
	if _left <= 0:
		if not _own:
			_hide_tools(false)
		set_process(false)
		var img := _vp.get_texture().get_image() if not keep.is_empty() else null
		if img and not img.is_empty():  # une fois pour la session : l'image reste, le monde à part s'en va
			_kept[keep] = ImageTexture.create_from_image(img)
			texture = _kept[keep]
			_vp.queue_free()
		return
	if fit:  # proportions du contrôle, une fois placé
		if size.x < 1.0 or size.y < 1.0:
			return
		_vp.size = Vector2i((size * sharp).round())
	_left -= 1
	if not _own:
		_hide_tools(true)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## Carte jamais montrée (encore en attente à la fermeture) : sa vue n'est dans aucun arbre, elle part avec elle.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for n in [_vp, _cam]:
			if is_instance_valid(n) and n.get_parent() == null:
				n.free()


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
