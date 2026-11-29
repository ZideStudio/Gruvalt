class_name WaterShader
extends RefCounted
## Shader de l'eau de l'inondation, à trois paliers (ArtStyle.QUALITY, clé « water ») : une seule source, TIER défini
## en tête. 0 (moyen) : opaque, bandes toon selon l'angle, vaguelettes (normales de deux bruits qui défilent en sens
## contraires), reflets des lampes, écume le long des murs et des blocs qui traversent la surface (positions passées en
## uniformes). 1 (haut) : teinte et transparence selon l'épaisseur d'eau (texture de profondeur : transparente au bord,
## opaque dès quelques dizaines de centimètres, rien d'enfoui ne se voit ; ce qui sort de l'eau fait mousser), ronds à
## chaque chute. 2 (épique) : en plus, le fond ondule (réfraction de l'image). Pas d'ombre, pas de
## brume volumétrique : rien de plus à payer que le plan lui-même.

const SOURCE := """
shader_type spatial;
#if TIER == 0
render_mode cull_back, shadows_disabled;
#else
render_mode blend_mix, depth_draw_always, cull_back, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
#endif
#if TIER == 2
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
#endif

uniform vec3 shallow : source_color = vec3(0.18, 0.46, 0.5);
uniform vec3 deep : source_color = vec3(0.03, 0.12, 0.2);
uniform vec3 foam_color : source_color = vec3(0.86, 0.93, 0.95);
uniform vec2 center = vec2(0.0);  // centre de la salle (monde)
uniform float half_size = 20.0;
uniform float now = 0.0;  // horloge des ronds (s)
uniform vec4 ripples[8];  // x, z (monde), départ (now), force
uniform vec2 blocks[32];  // centres des dalles qui sortent de l'eau (monde)
uniform float block_half = 1.0;  // demi-côté d'une dalle
uniform int block_count = 0;

varying vec3 wp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float swell(vec2 p) {
	float h = vnoise(p * 0.9 + vec2(now * 0.35, now * 0.2)) * 0.6;
	h += vnoise(p * 2.3 - vec2(now * 0.5, now * 0.15)) * 0.3;
	for (int i = 0; i < 8; i++) {
		vec4 r = ripples[i];
		float age = now - r.z;
		if (r.w > 0.0 && age > 0.0 && age < 2.5) {
			float d = distance(p, r.xy) - age * 2.2;
			h += r.w * exp(-d * d * 6.0) * (1.0 - age / 2.5) * sin(d * 9.0);
		}
	}
	return h;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float e = 0.12;
	float h0 = swell(p);
	vec3 n = normalize(vec3((h0 - swell(p + vec2(e, 0.0))) * 0.9, e, (h0 - swell(p + vec2(0.0, e))) * 0.9));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float band = floor((1.0 - facing) * 3.0 + 0.5) / 3.0;  // bandes toon : plus clair à l'oblique
	vec3 col = mix(deep, shallow, 0.35 + 0.65 * band);
	float wall = half_size - max(abs(p.x - center.x), abs(p.y - center.y));
	float foam = 1.0 - smoothstep(0.08, 0.45, wall + 0.12 * vnoise(p * 3.0 + now));
	for (int i = 0; i < block_count; i++) {
		vec2 d = abs(p - blocks[i]) - vec2(block_half);
		float dist = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
		foam = max(foam, 1.0 - smoothstep(0.02, 0.28, dist + 0.07 * vnoise(p * 4.0 + now)));
	}
#if TIER >= 1
	float scene = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	float thick = max(VERTEX.z - v.z / v.w, 0.0);  // eau traversée par le regard (m)
	foam = max(foam, 1.0 - smoothstep(0.0, 0.06, thick + 0.02 * vnoise(p * 5.0 - now)));  // au ras seulement
	float murk = smoothstep(0.0, 0.35, thick);  // opaque dès qu'il y a de l'eau : rien d'enfoui ne transparaît
	col = mix(shallow, deep, clamp(thick * 0.45, 0.0, 1.0)) * (0.7 + 0.5 * band);
	ALPHA = mix(0.5, 1.0, murk);
#endif
#if TIER == 2
	vec3 under = textureLod(screen_tex, SCREEN_UV + n.xz * 0.035, 0.0).rgb;
	col = mix(under * vec3(0.55, 0.8, 0.85), col, mix(0.3, 1.0, murk));
	ALPHA = 0.999;  // l'image du fond est déjà mêlée : presque opaque, mais dans la passe transparente
#endif
	ALBEDO = mix(col, foam_color, foam * 0.85);
	ROUGHNESS = 0.06 + foam * 0.6;
	SPECULAR = 0.7;
	METALLIC = 0.0;
}
"""

static var _shaders := {}


## Le shader du palier tier (0, 1 ou 2), compilé une fois.
static func shader(tier: int) -> Shader:
	if not _shaders.has(tier):
		var sh := Shader.new()
		sh.code = SOURCE.replace("shader_type spatial;", "shader_type spatial;\n#define TIER %d" % tier)
		_shaders[tier] = sh
	return _shaders[tier]
