class_name ToolSlot
extends Control
## Emplacement d'outil (barre du HUD, inventaire) : l'icône, sans cadre, et une barre en dessous ; allumée (outil en
## main, emplacement survolé), elle s'éclaircit et rayonne d'un halo flou qui scintille.

const GLOW_SHADER := """
shader_type canvas_item;
uniform float on = 0.0;
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float h = abs(UV.y - 0.5) * 2.0;  // 0 au milieu de la barre, 1 au bord du halo
	float ends = smoothstep(0.0, 0.1, UV.x) * smoothstep(1.0, 0.9, UV.x);
	float core = 1.0 - smoothstep(0.12, 0.24, h);
	float glow = exp(-h * h * 5.0) * on;
	float shimmer = 0.7 + 0.3 * sin(TIME * 5.0 - UV.x * 9.0 + seed);
	float spark = step(0.93, hash(vec2(floor(UV.x * 18.0), floor(TIME * 7.0 + seed)))) * on;
	float a = ends * (core * mix(0.35, 1.0, on) * (1.0 + spark * 0.6) + glow * 0.55 * shimmer);
	COLOR = vec4(mix(vec3(0.62, 0.63, 0.66), vec3(1.0, 0.97, 0.88), on), clamp(a, 0.0, 1.0));
}
"""
const GLOW_H := 12.0  # hauteur du halo, barre comprise
const FADE := 0.15

static var _shader: Shader

var id := ""
var icon := Icon.new()
var on := false
var _bar := ColorRect.new()
var _mat := ShaderMaterial.new()
var _tween: Tween


func _init(icon_px: float) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(icon_px * 1.3, icon_px + GLOW_H)
	size = custom_minimum_size
	pivot_offset = size / 2
	if not _shader:
		_shader = Shader.new()
		_shader.code = GLOW_SHADER
	_mat.shader = _shader
	_mat.set_shader_parameter("seed", randf() * 10.0)
	icon.visible = false  # vide tant que show_tool ne lui donne pas d'outil (id "")
	add_child(icon)
	icon.position = Vector2((size.x - icon_px) / 2, 0)
	icon.size = Vector2(icon_px, icon_px)
	_bar.material = _mat
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	_bar.position = Vector2(size.x * 0.1, icon_px)
	_bar.size = Vector2(size.x * 0.8, GLOW_H)
	light(false, true)


## Outil affiché ("" : emplacement vide, la barre seule).
func show_tool(t: String) -> void:
	if t == id:
		return
	id = t
	icon.visible = t != ""
	if t != "":
		icon.kind = GameState.slot_kind(t)
		icon.queue_redraw()


func light(lit: bool, now := false) -> void:
	if lit == on and not now:
		return
	on = lit
	icon.modulate = Color.WHITE if lit else Color(0.78, 0.78, 0.8, 0.85)
	if _tween:
		_tween.kill()
	if now:
		_mat.set_shader_parameter("on", 1.0 if lit else 0.0)
		return
	_tween = create_tween()
	_tween.tween_method(func(v: float): _mat.set_shader_parameter("on", v), _mat.get_shader_parameter("on"), 1.0 if lit else 0.0, FADE)
