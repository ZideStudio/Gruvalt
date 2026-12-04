class_name UnderWater
extends Node
## Le joueur dans l'eau de l'inondation : la marche ralentit avec la profondeur (Player.pace) ; la tête sous l'eau,
## la vue se trouble (image qui ondule, un peu floue, teintée, assombrie sur les bords, brume d'eau courte :
## ArtStyle.haze) ; une petite jauge en bas au milieu de l'écran (breath, de 0 à 1) montre le temps passé dans l'eau
## avant de perdre. Suit l'eau d'elle-même jusqu'à sa disparition (la vidange de la fin compris).

const SWIM := 0.5  # vitesse de marche, de l'eau jusqu'au torse
const WADE := 1.2  # profondeur où la marche est la plus lente (m)
const TINT := Color(0.1, 0.34, 0.38)
const MURK := 0.22  # densité de la brume sous l'eau
const FADE := 6.0  # bascule de la vue (1/s)
const BAR := Vector2(220, 8)
const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV + vec2(sin(SCREEN_UV.y * 22.0 + TIME * 2.1), cos(SCREEN_UV.x * 17.0 + TIME * 1.6)) * 0.005 * amount;
	vec3 c = textureLod(screen_tex, uv, 1.6 * amount).rgb;
	c = mix(c, c * vec3(0.4, 0.78, 0.86) + vec3(0.0, 0.04, 0.06), amount);
	float edge = smoothstep(0.35, 1.0, length(UV - 0.5) * 1.5);
	COLOR = vec4(c * (1.0 - 0.55 * edge * amount), amount);
}
"""

var w: MineFloor
var water: FloodWater
var breath := 0.0  # temps passé dans l'eau, en part du temps permis (0 : au sec)
var _amount := 0.0
var _layer := CanvasLayer.new()
var _view := ColorRect.new()
var _bar := Control.new()
var _fill := ColorRect.new()


func _init(world: MineFloor, flood: FloodWater) -> void:
	w = world
	water = flood


func _ready() -> void:
	_layer.layer = -2  # sous le post-traitement de la DA (-1) et le HUD
	add_child(_layer)
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	m.shader = sh
	_view.material = m
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.visible = false
	_layer.add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.visible = false
	w.hud.add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.offset_left = -BAR.x / 2.0
	_bar.offset_right = BAR.x / 2.0
	_bar.offset_top = -108.0  # au-dessus de l'aide et de la barre d'outils
	_bar.offset_bottom = -108.0 + BAR.y
	var back := ColorRect.new()
	back.color = Color(0.0, 0.0, 0.0, 0.55)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_fill)
	_fill.position = Vector2(1, 1)


func _process(delta: float) -> void:
	var p := w.player
	var level := water.global_position.y
	var depth := level - p.global_position.y
	p.pace = lerpf(1.0, SWIM, clampf(depth / WADE, 0.0, 1.0)) if depth > 0.0 else 1.0
	var want := 1.0 if p.cam.global_position.y < level else 0.0
	var a := move_toward(_amount, want, FADE * delta)
	if a != _amount:
		_amount = a
		_view.visible = a > 0.0
		(_view.material as ShaderMaterial).set_shader_parameter("amount", a)
		ArtStyle.haze(w, TINT, MURK, a)
	_bar.visible = breath > 0.0
	if _bar.visible:
		var k := clampf(breath, 0.0, 1.0)
		_fill.size = Vector2((BAR.x - 2.0) * (1.0 - k), BAR.y - 2.0)  # l'air qui reste
		_fill.color = Color(0.55, 0.85, 1.0).lerp(Color(1.0, 0.2, 0.15), smoothstep(0.4, 0.9, k))


func _exit_tree() -> void:
	w.player.pace = 1.0
	if _amount > 0.0:
		ArtStyle.haze(w, TINT, 0.0)
	if is_instance_valid(_bar):
		_bar.queue_free()
