class_name HologramView
extends SubViewport
## Projection d'un hologramme (Hologram), un peu pixélisée et floue : son corps et la main de sa vue (HologramRig,
## SpectateHand) vivent dans le monde à part de ce SubViewport, aux mêmes coordonnées que notre salle, rendus en basse
## résolution (LINES rangs sur la hauteur de l'écran) par une caméra calée à chaque image sur la nôtre. Un carré face à
## notre caméra (quad), au milieu du corps un peu avancé vers nous, recolle l'image dans notre salle
## (HologramShader.PROJECTION, par SCREEN_UV) ; il a une profondeur : murs, blocs et mobilier devant lui le cachent
## comme un vrai corps. Le feu du gagnant ou d'un bonus en cours (burn, HologramFire) s'y ajoute. Rendu seulement quand
## il se voit.

const LINES := 240  ## rangs de l'image sur la hauteur de l'écran : moins, de plus gros pixels
const SIZE := 3.2  ## m, côté du carré qui la recolle (le corps entier, outil compris)
const AHEAD := 0.3  ## m, carré avancé vers nous depuis le milieu du corps : la profondeur de son avant
const BURN := 0.6  ## s, le feu prend ou s'éteint (burn)

var eye := Camera3D.new()  ## la caméra de l'image, calée sur la nôtre
var quad := MeshInstance3D.new()
var fire := 0.0  ## feu, de 0 à 1 (burn)
var _mat: ShaderMaterial


## holder : l'hologramme, qui porte ce SubViewport et le carré (dans notre monde).
func setup(holder: Node3D, seed: float) -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_DISABLED
	screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	use_taa = false
	positional_shadow_atlas_size = 0
	gui_disable_input = true
	size = Vector2i(LINES * 16 / 9, LINES)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	holder.add_child(self)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	eye.environment = env
	add_child(eye)
	eye.current = true
	_mat = HologramShader.projection(get_texture(), seed)
	quad.mesh = QuadMesh.new()
	quad.material_override = _mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.top_level = true
	quad.visible = false
	holder.add_child(quad)


## Rendue et recollée seulement quand l'hologramme se voit.
func active(on: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	quad.visible = on


## Une image : cam, notre caméra ; mid, le milieu du corps (global) ; reach, écart (m) de ce qui l'accompagne au sol
## (HologramSlabs.reach) : le carré grandit pour le couvrir.
func frame(cam: Camera3D, mid: Vector3, reach := 0.0) -> void:
	var screen := cam.get_viewport().get_visible_rect().size
	var want := Vector2i(maxi(roundi(LINES * screen.x / maxf(screen.y, 1.0)), 1), LINES)
	if size != want:
		size = want
	_mat.set_shader_parameter("texel", Vector2.ONE / Vector2(want))
	eye.global_transform = cam.global_transform
	eye.projection = cam.projection
	eye.keep_aspect = cam.keep_aspect
	eye.fov = cam.fov
	eye.size = cam.size
	eye.near = cam.near
	eye.far = cam.far
	eye.h_offset = cam.h_offset
	eye.v_offset = cam.v_offset
	var b := cam.global_basis.orthonormalized()
	var at := mid + (cam.global_position - mid).normalized() * AHEAD
	var side := maxf(SIZE, (reach + 0.15) * 2.0) + HologramFire.ROOM * fire
	quad.global_transform = Transform3D(Basis(b.x * side, b.y * side, b.z), at)


## Tranche décalée : rangs de l'écran entre band.x et band.y (0 en haut, 1 en bas), poussés de off (part de l'écran).
func glitch(band: Vector2, off: float) -> void:
	_mat.set_shader_parameter("band", band)
	_mat.set_shader_parameter("glitch", off)


## Gagnant du classement ou bonus en cours (Holograms) : en flammes, à sa teinte ; elles montent ou rentrent en BURN s.
func burn(on: bool, delta: float) -> void:
	fire = move_toward(fire, 1.0 if on else 0.0, delta / BURN)


## Une image du feu, après frame : dissolve, la dissolution du corps (les flammes rentrent avec elle) ; le reste, comme
## HologramFire.aim.
func flames(cam: Camera3D, dissolve: float, mid: Vector3, feet: Vector3, top: Vector3, slab: bool) -> void:
	HologramFire.aim(_mat, cam, fire * dissolve, mid, feet, top, slab)


func tint(c: Color) -> void:
	_mat.set_shader_parameter("tint", c)
