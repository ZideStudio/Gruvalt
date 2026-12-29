class_name HologramShader
extends RefCounted
## Matériaux des hologrammes (Holograms). Corps (dans le monde à part de HologramView) : opaque et sans lumière,
## teinte du membre, liseré de Fresnel, dessus un peu plus clair pour lire les formes, tenue rayée du prisonnier
## (stripes) ; fondu en dissolution : des cubes de PIXEL m, dans le repère de chaque pièce (ils ne glissent pas quand il
## bouge), s'effacent sous le seuil presence, ceux de la frontière brillent. Projection (PROJECTION, dans notre salle) :
## l'image basse résolution du corps recollée à l'écran (SCREEN_UV) en pixels francs, avec un halo flou, lignes de
## balayage sur ses rangs qui montent, scintillement, parfois une tranche décalée (glitch) ; translucide, plus opaque
## sur le liseré, plus vive que 1 (le bloom l'étale) ; fire (gagnant du classement, bonus en cours) : un peu plus vive
## encore, en flammes (HologramFire). Faisceaux : additifs, plus vifs aux bouts, impulsions qui filent
## de la caméra vers lui, pâles. Pixels du transfert (PIXELS, HologramTransfer) : additifs, opacité par instance.

## Une teinte par membre, d'après sa place dans l'anneau (Net.seats) : la même chez tous ; au-delà, plus claire puis
## plus sombre (tint_of).
const TINTS := [
	Color(0.3, 0.9, 1.0), Color(0.35, 1.0, 0.45), Color(1.0, 0.35, 0.9), Color(1.0, 0.6, 0.2), Color(1.0, 0.92, 0.3),
	Color(0.35, 0.5, 1.0), Color(1.0, 0.5, 0.65), Color(0.7, 1.0, 0.25), Color(0.65, 0.4, 1.0), Color(1.0, 0.3, 0.3),
]
const PIXEL := 0.04  ## côté des cubes de la dissolution (m)

const BODY := """
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float presence = 1.0;
uniform float stripes = 0.0;
uniform float seed = 0.0;
uniform float pixel = 0.04;
uniform vec2 cut = vec2(-10000.0, -9999.0);
varying vec3 local;
varying float height;
void vertex() {
	local = VERTEX;
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719)) + seed) * 43758.5453);
}
void fragment() {
	float h = hash(floor(local / pixel));
	float p = presence * smoothstep(cut.x, cut.y, height);
	if (h >= p) {
		discard;
	}
	float edge = p < 0.999 ? smoothstep(p - 0.15, p, h) : 0.0;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	float top = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.12;
	float band = stripes > 0.5 && mod(floor(local.y / 0.09), 2.0) < 1.0 ? 0.6 : 1.0;
	ALBEDO = min(tint.rgb * (0.5 + rim * 0.9 + top) * band + vec3(edge), vec3(1.0));
}
"""

const PROJECTION := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D px : source_color, filter_nearest, repeat_disable;
uniform sampler2D soft : source_color, filter_linear, repeat_disable;
uniform vec2 texel = vec2(0.003, 0.004);
uniform float glitch = 0.0;
uniform vec2 band = vec2(-1.0, -1.0);
uniform float seed = 0.0;
""" + HologramFire.CODE + """
void fragment() {
	vec2 uv = SCREEN_UV;
	if (uv.y > band.x && uv.y < band.y) {
		uv.x += glitch;
	}
	vec4 c = texture(px, uv);
	vec4 s = vec4(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854;
		vec4 t = texture(soft, uv + vec2(cos(a), sin(a)) * texel * 1.6);
		s += vec4(t.rgb * t.a, t.a);
	}
	s /= 8.0;
	vec3 halo = s.rgb / max(s.a, 0.001);
	vec3 col = mix(halo, mix(c.rgb, halo, 0.25), c.a);
	float row = floor(uv.y / texel.y + TIME * 5.0);
	float scan = mod(row, 3.0) < 1.0 ? 0.6 : 1.0;
	float flick = 0.88 + 0.12 * sin(TIME * 53.0 + seed) * sin(TIME * 7.3 + seed * 3.0);
	float lum = max(col.r, max(col.g, col.b));
	float a = max(c.a * (0.3 + 0.55 * lum), s.a * 0.35);
	col *= mix(scan, 1.0, fire * 0.5) * 1.6 * (1.0 + 0.5 * fire);
	a = clamp(a * flick, 0.0, 1.0);
	if (fire > 0.0) {  // par-dessus le halo et le corps
		vec4 f = blaze(uv, c.a);
		float under = a * (1.0 - f.a);
		a = f.a + under;
		col = (f.rgb * mix(scan, 1.0, 0.6) * f.a + col * under) / max(a, 0.001);
	}
	ALBEDO = col;
	ALPHA = a;
}
"""

const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float strength = 0.0;
uniform float seed = 0.0;
varying float along;
void vertex() {
	along = VERTEX.z + 0.5;
}
void fragment() {
	float flick = 0.85 + 0.15 * sin(TIME * 41.0 + seed * 7.0);
	float pulse = pow(fract(along * 3.0 - TIME * 1.6 + seed), 6.0);
	float ends = 0.3 + 0.7 * max(1.0 - along * 5.0, 0.0) + 0.6 * smoothstep(0.85, 1.0, along);
	float a = ends * 0.2 + pulse * 0.35;
	ALBEDO = tint.rgb;
	ALPHA = clamp(strength * flick * a, 0.0, 1.0);
}
"""

const PIXELS := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.3, 0.9, 1.0, 1.0);
varying float fade;
void vertex() {
	fade = INSTANCE_CUSTOM.a;
}
void fragment() {
	ALBEDO = tint.rgb * 1.5;
	ALPHA = fade;
}
"""

static var _shaders := {}


## Teinte de la place seat dans l'anneau.
static func tint_of(seat: int) -> Color:
	var c: Color = TINTS[seat % TINTS.size()]
	var lap := int(seat / float(TINTS.size()))
	return c if lap == 0 else (c.lightened(0.45) if lap == 1 else c.darkened(0.3))


static func body(tint: Color, seed: float) -> ShaderMaterial:
	var m := _material(BODY)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("pixel", PIXEL)
	return m


## Projection d'une image (HologramView) : pixels francs et halo flou tirés de la même texture.
static func projection(image: Texture2D, seed: float) -> ShaderMaterial:
	var m := _material(PROJECTION)
	m.set_shader_parameter("px", image)
	m.set_shader_parameter("soft", image)
	m.set_shader_parameter("seed", seed)
	HologramFire.setup(m)
	return m


static func beam(tint: Color, seed: float) -> ShaderMaterial:
	var m := _material(BEAM)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("seed", seed)
	return m


static func pixels(tint: Color) -> ShaderMaterial:
	var m := _material(PIXELS)
	m.set_shader_parameter("tint", tint)
	return m


static func _material(code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	return m
