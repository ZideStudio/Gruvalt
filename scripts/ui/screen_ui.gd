class_name ScreenUI
extends MeshInstance3D
## Écran 3D interactif : une interface 2D (root) rendue dans un SubViewport et plaquée sur un quad (+z local),
## ou sur une bande incurvée (curve : rayon de courbure, axe vertical devant l'écran).
## Le réticule du joueur sert de curseur (aim + click) ; en mode focus, la caméra se cadre devant l'écran (ou
## seulement sa zone centrale focus_size), sans HUD ni outil en main, et la souris pilote directement
## l'interface (Échap pour revenir).

signal focus_changed(on: bool)

const PAN := 1.5  # glissé du trackpad qui vaut un cran de molette
const SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled;  // un écran émet sa lumière : la brume ne le délave pas en gris
uniform sampler2D screen_tex : source_color, filter_linear;  // lissé : texte lisible de biais et de loin
uniform float bulge = 0.0;
uniform float scan = 0.0;
uniform float gain = 1.0;
void fragment() {
	vec2 c = UV - 0.5;
	vec2 uv = 0.5 + c * (1.0 + dot(c, c) * bulge);
	vec3 col = texture(screen_tex, uv).rgb;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) { col = vec3(0.0); }
	col *= 1.0 - scan + scan * sin(uv.y * float(textureSize(screen_tex, 0).y) * 3.14159);
	col *= 1.0 - dot(c, c) * bulge * 7.5;
	col *= 1.0 - scan * 0.2 * sin(TIME * 47.0);
	ALBEDO = col * gain;
}
"""

var vp := SubViewport.new()
var root := Control.new()
var screen_size: Vector2
var bulge := 0.0
var curve := 0.0  # rayon de courbure (m), 0 = plat
var focused := false
var focus_size := Vector2.ZERO  # zone centrale (m) cadrée exactement en vue écran ; nulle = tout l'écran, avec marge
var key_handler := Callable()  # en focus : reçoit touches et clics d'abord (hors molette) ; true s'il les garde
var wheel_handler := Callable()  # en focus : reçoit la molette (true vers le bas) avant l'interface ; true s'il la garde
var _player: Player
var _hovered: BaseButton  # bouton actif sous le curseur : un son quand il change, un autre au clic
var _uv := Vector2(-1, -1)
var _panned := 0.0  # glissé du trackpad pas encore compté en cran de molette (_pan)
var _cam_rest: Transform3D  # pose de la caméra dans le joueur, à retrouver en sortant
var _cam_view: Transform3D  # pose devant l'écran, dans le monde : le corps peut encore bouger (saut, élan)
var _blend := 0.0  # 0 : vue du joueur, 1 : cadrée devant l'écran ; appliqué à chaque image tant qu'il n'est pas nul
var _blend_tw: Tween


## Thème commun des écrans : boutons à fond plein et liseré, survol plus clair, désactivé assombri.
static func make_theme(font_size: int, base: Color, border: Color, text: Color) -> Theme:
	var theme := Theme.new()
	theme.default_font = UiKit.TEXT_FONT
	theme.default_font_size = UiKit.size(font_size)
	var normal := StyleBoxFlat.new()
	normal.bg_color = base
	normal.border_color = border
	normal.set_border_width_all(1)
	normal.set_content_margin_all(3)
	normal.set_corner_radius_all(3)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = base.lightened(0.3)
	var off: StyleBoxFlat = normal.duplicate()
	off.bg_color = base.darkened(0.55)
	off.border_color = border.darkened(0.5)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", hover)
	theme.set_stylebox("disabled", "Button", off)
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Label", text)
	theme.set_color("font_color", "Button", text)
	theme.set_color("font_disabled_color", "Button", text.darkened(0.55))
	return theme


## crt : écran cathodique (bombé, lignes de balayage, scintillement) ; sinon écran plat, ou incurvé de rayon
## radius. gain : luminosité. Rendu seulement quand l'écran est à l'image.
func setup(res: Vector2i, size_m: Vector2, theme: Theme, crt := false, radius := 0.0, gain := 1.0) -> void:
	set_process(false)  # seulement le temps d'un cadrage (_glide)
	screen_size = size_m
	bulge = 0.12 if crt else 0.0
	curve = radius
	vp.size = res
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	root.theme = theme
	root.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # les textes passent déjà par tr()
	vp.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if curve > 0.0:
		mesh = Shapes.arc_strip(curve, size_m.x / (2.0 * curve), size_m.y, 48)
	else:
		var quad := QuadMesh.new()
		quad.size = size_m
		mesh = quad
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("screen_tex", vp.get_texture())
	mat.set_shader_parameter("bulge", bulge)
	mat.set_shader_parameter("scan", 0.2 if crt else 0.0)
	mat.set_shader_parameter("gain", gain)
	material_override = mat


## Écran figé (salle voisine) : rendu le temps que tout s'affiche, puis plus jamais.
func bake() -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.create_tween().tween_callback(vp.set.bind("render_target_update_mode", SubViewport.UPDATE_DISABLED)).set_delay(0.5)


## Point de l'écran touché par un rayon, en UV (à côté ou hors de portée : en dehors de [0, 1]).
func uv_from_ray(origin: Vector3, dir: Vector3, reach := INF) -> Vector2:
	var inv := global_transform.affine_inverse()
	var o := inv * origin
	var d := inv.basis * dir
	if curve > 0.0:
		return _uv_on_curve(o, d, reach)
	if absf(d.z) < 0.0001 or -o.z / d.z < 0.0 or -o.z / d.z > reach:
		return Vector2(-1, -1)
	var p := o - d * (o.z / d.z)
	var c := Vector2(p.x / screen_size.x, -p.y / screen_size.y)
	return Vector2(0.5, 0.5) + c * (1.0 + c.dot(c) * bulge)


## Écran incurvé : rayon (local) contre le cylindre de l'écran, d'axe vertical en (0, ·, curve). On est dans le
## cylindre : la racine positive est le point de l'écran devant soi (ou, de dos, hors des UV).
func _uv_on_curve(o: Vector3, d: Vector3, reach: float) -> Vector2:
	var oz := o.z - curve
	var a := d.x * d.x + d.z * d.z
	var b := 2.0 * (o.x * d.x + oz * d.z)
	var disc := b * b - 4.0 * a * (o.x * o.x + oz * oz - curve * curve)
	if a < 0.000001 or disc < 0.0:
		return Vector2(-1, -1)
	var t := (-b + sqrt(disc)) / (2.0 * a)
	if t < 0.0 or t > reach:
		return Vector2(-1, -1)
	var p := o + d * t
	return Vector2(0.5 + atan2(p.x, curve - p.z) * curve / screen_size.x, 0.5 - p.y / screen_size.y)


## Réticule : à appeler chaque frame avec le rayon de la caméra.
func aim(origin: Vector3, dir: Vector3, reach: float) -> void:
	if not focused:
		_move(uv_from_ray(origin, dir, reach))


func _inside() -> bool:
	return _uv.x >= 0.0 and _uv.x <= 1.0 and _uv.y >= 0.0 and _uv.y <= 1.0


func _move(uv: Vector2) -> void:
	if uv == _uv:
		return
	_uv = uv
	var motion := InputEventMouseMotion.new()
	motion.position = uv * Vector2(vp.size)
	motion.global_position = motion.position
	vp.push_input(motion)
	_hover_sound()


## Clic au point visé par le réticule.
func click() -> void:
	if not _inside():
		return
	if _hovered:
		_sfx("click", -8.0)
	elif _disabled_under():
		_sfx("error", -6.0)  # achat impossible, bouton désactivé
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = _uv * Vector2(vp.size)
		ev.global_position = ev.position
		vp.push_input(ev)


## Vrai si le curseur est sur un bouton actif.
func hovering_clickable() -> bool:
	return _button() != null


## Point visé sur l'écran, en pixels du SubViewport ; (-1, -1) hors de l'écran.
func cursor() -> Vector2:
	return _uv * Vector2(vp.size) if _inside() else Vector2(-1, -1)


func _button() -> BaseButton:
	if not _inside():
		return null
	var p := _uv * Vector2(vp.size)
	for b in root.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(p):
			return b
	return null


## Vrai si le curseur est sur un bouton désactivé.
func _disabled_under() -> bool:
	var p := _uv * Vector2(vp.size)
	for b in root.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and b.disabled and b.get_global_rect().has_point(p):
			return true
	return false


func _hover_sound() -> void:
	var b := _button()
	if b != _hovered:
		_hovered = b
		if b:
			_sfx("hover", Sfx.HOVER_DB)


func _sfx(id: String, db: float) -> void:
	var w := get_tree().current_scene as MineFloor
	if w:
		w.sfx.ui(id, db)


func focus(player: Player) -> void:
	if focused:
		return
	_player = player
	focused = true
	player.locked = true
	player.velocity = Vector3(0, player.velocity.y, 0)  # l'élan s'arrête ; un saut retombe sous la vue
	if _blend <= 0.0:  # pas en plein retour : la pose de repos est encore celle d'avant
		_cam_rest = player.cam.transform
		_cam_rest.basis = Basis.from_euler(Vector3(player.cam.rotation.x, 0, 0))  # sans le roulis d'une glissade
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.show_tools(false)
	var aspect := player.get_viewport().get_visible_rect().size.aspect()
	var fit := maxf(screen_size.y * 1.15, screen_size.x * 1.1 / aspect)
	if focus_size != Vector2.ZERO:
		fit = maxf(focus_size.y, focus_size.x / aspect) * 1.12  # un peu de recul : rien ne touche les bords
	var dist := fit / (2.0 * tan(deg_to_rad(player.cam.fov) / 2.0))
	_cam_view = Transform3D(Basis(), global_position + global_basis.z * dist).looking_at(global_position, Vector3.UP)
	_glide(1.0, 0.45)
	ArtStyle.screen_focus(player.world, true)
	focus_changed.emit(true)


func unfocus() -> void:
	if not focused:
		return
	focused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var p := _player
	_glide(0.0, 0.35).tween_callback(func():
		p.cam.transform = _cam_rest
		p.locked = false
		p.show_tools(true))
	ArtStyle.screen_focus(p.world, false)
	focus_changed.emit(false)


## Mène _blend vers to ; la caméra suit à chaque image (_process), entre la vue du joueur, où qu'il soit, et l'écran.
func _glide(to: float, time: float) -> Tween:
	if _blend_tw:
		_blend_tw.kill()  # une entrée et une sortie rapprochées ne se disputent pas la caméra
	set_process(true)
	_blend_tw = create_tween()
	_blend_tw.tween_property(self, "_blend", to, time * absf(to - _blend)).set_trans(Tween.TRANS_SINE)
	return _blend_tw


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		set_process(false)
		return
	var cam := _player.cam
	cam.global_transform = (_player.global_transform * _cam_rest).interpolate_with(_cam_view, _blend)
	if _blend <= 0.0 and not focused:
		set_process(false)


## Glissé à deux doigts : la liste sous le curseur le prend tel quel (ScrollContainer) ; ailleurs, chaque PAN de
## glissé vaut un cran de molette pour wheel_handler (page suivante…).
func _pan(e: InputEventPanGesture) -> void:
	_panned += e.delta.y
	var kept := false
	if absf(_panned) >= PAN:
		kept = wheel_handler.is_valid() and wheel_handler.call(_panned > 0.0)
		_panned = 0.0
	if not kept:
		var ev: InputEventPanGesture = e.duplicate()
		ev.position = _uv * Vector2(vp.size)
		vp.push_input(ev)
	get_viewport().set_input_as_handled()


func _input(e: InputEvent) -> void:
	if not focused:
		return
	var button: bool = e is InputEventMouseButton and (e.button_index < MOUSE_BUTTON_WHEEL_UP or e.button_index > MOUSE_BUTTON_WHEEL_RIGHT)
	if (e is InputEventKey or button) and e.is_pressed() and not e.is_echo() and key_handler.is_valid() and key_handler.call(e):
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		unfocus()
	elif e is InputEventPanGesture:  # trackpad (macOS) : deux doigts, comme la molette
		_pan(e)
	elif e is InputEventMouse:
		var cam := _player.cam
		_uv = uv_from_ray(cam.project_ray_origin(e.position), cam.project_ray_normal(e.position))
		var wheel: bool = e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		if wheel and wheel_handler.is_valid() and (not e.pressed or wheel_handler.call(e.button_index == MOUSE_BUTTON_WHEEL_DOWN)):
			get_viewport().set_input_as_handled()  # gardée (page suivante…) ; son relâchement aussi
			return
		var ev: InputEventMouse = e.duplicate()
		ev.position = _uv * Vector2(vp.size)
		ev.global_position = ev.position
		vp.push_input(ev)
		if ev is InputEventMouseMotion:
			_hover_sound()
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and _hovered:
			_sfx("click", -8.0)
		get_viewport().set_input_as_handled()
