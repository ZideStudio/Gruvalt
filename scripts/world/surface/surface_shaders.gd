class_name SurfaceShaders
extends RefCounted
## Sources des shaders du 0 (Surface) et de la chute (ElevatorCrash) : herbe, vitres qui mentent, brume, étourdissement.

## Touffes d'herbe du 0 (SurfaceFlora, MultiMesh coloré par instance, couleur en sRGB) : elles ondulent au vent,
## d'autant plus qu'on monte le long du brin ; pied un peu plus sombre. Éclairées comme le sol : normale vers le ciel
## des deux côtés du brin (sinon son revers passe au noir), et ombre toon adoucie (l'ombre garde la moitié du soleil).
const GRASS := """
shader_type spatial;
render_mode specular_disabled, cull_disabled;

varying float h;

void vertex() {
	h = VERTEX.y;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = sin(TIME * 1.6 + o.x * 0.31 + o.z * 0.23) * 0.6 + sin(TIME * 2.9 + o.x * 0.83 - o.z * 0.4) * 0.25;
	VERTEX.x += s * h * h * 0.6;
	VERTEX.z += s * h * h * 0.3;
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(0.75, 1.1, clamp(h * 2.5, 0.0, 1.0));
	ROUGHNESS = 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(0.5, 1.0, smoothstep(0.04, 0.2, d)) / PI;
}
"""

## Vitres de la cabine au 0 (Surface) : elles montrent l'image du cratère vert (rendu à part, même cadrage que la vue
## du joueur) au lieu de ce qu'il y a derrière ; un voile bleuté et un reflet en bord de vitre pour qu'on y croie.
## Opaques : les contours du rendu principal ne dessinent pas le vrai paysage par-dessus.
const PORTAL := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

uniform sampler2D view : source_color, filter_linear;

void fragment() {
	vec3 c = texture(view, SCREEN_UV).rgb;
	float f = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(c * vec3(0.94, 0.98, 1.0), vec3(0.78, 0.9, 0.96), 0.06 + 0.3 * f);
}
"""

## Mots des vitres de la cabine au 0 (GlassWords), sur un pan collé à l'intérieur de chaque panneau : lettres
## blanches (canal bleu du texte), bord noir (vert), halo (rouge) : la bordure, qui montre une image figée du cratère
## vert, posée sur les portes (UV), un peu plus vive que la vitre.
const GLASS_WORDS := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D words : hint_default_black, filter_nearest;
uniform sampler2D view : source_color, filter_linear;
instance uniform vec2 part = vec2(0.0, 1.0);

void fragment() {
	vec2 uv = vec2(part.x + UV.x * part.y, UV.y);
	vec3 m = texture(words, uv).rgb;
	vec3 c = mix(texture(view, uv).rgb * 1.12, vec3(0.0), m.g);
	ALBEDO = mix(c, vec3(1.0), m.b);
	ALPHA = max(m.r, max(m.g, m.b));
}
"""

## Brume du vrai paysage du 0 (Surface) : panneau toujours tourné vers la caméra (autour de la verticale), à sa taille
## d'instance ; nappe douce et déchirée (bruit qui dérive), fondue là où elle touche le sol et effacée de près.
const MIST := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 tint : source_color = vec3(0.7, 0.68, 0.65);
uniform float soft = 3.0;  // fondu contre le sol et les pierres (m)
instance uniform float seed = 0.0;
instance uniform float opacity = 0.5;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float shape = 1.0 - smoothstep(0.2, 1.0, length(d * vec2(1.0, 1.2)));
	vec2 q = UV * vec2(3.0, 1.6) + vec2(seed * 7.31 + TIME * 0.025, seed * 3.17);
	float n = noise(q) * 0.65 + noise(q * 2.3 - vec2(TIME * 0.018, 0.0)) * 0.35;
	float a = shape * smoothstep(0.2, 0.7, n) * opacity;
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 wp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	wp.xyz /= wp.w;
	a *= clamp(1.0 - smoothstep(wp.z + soft, wp.z, VERTEX.z), 0.0, 1.0);
	a *= smoothstep(1.5, 7.0, -VERTEX.z);
	ALBEDO = tint;
	ALPHA = a;
}
"""

## Sonné, après la chute (ElevatorCrash) : l'image se brouille (mipmaps de l'écran), se dédouble en tanguant, et le bord
## du champ de vision s'assombrit ; amount de 1 (au choc) à 0.
const DAZE := """
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;

void fragment() {
	float lod = amount * 4.0;
	vec2 ghost = vec2(sin(TIME * 2.7), cos(TIME * 1.9)) * 0.018 * amount;
	vec3 c = mix(textureLod(screen, SCREEN_UV, lod).rgb, textureLod(screen, SCREEN_UV + ghost, lod * 0.6).rgb, 0.45 * amount);
	float edge = smoothstep(0.35, 1.1, length((SCREEN_UV - 0.5) * vec2(1.0, 0.75)) * 1.4);
	c = mix(c, c * 0.25, edge * amount * 0.8);
	COLOR = vec4(c, 1.0);
}
"""
