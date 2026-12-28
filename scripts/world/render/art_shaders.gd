class_name ArtShaders
extends RefCounted
## Sources des shaders de la DA (ArtStyle) : surface procédurale (béton, carrelage, tissu, métal, tôle, carcasse de
## machine, bandes « danger » ; roche des blocs : RockShader, à ses repères « // @rock_… ») et post-traitement plein écran (vignette, aberration, grain).

const SURFACE := """
shader_type spatial;

uniform bool use_vertex = false;
uniform vec3 tint : source_color = vec3(0.63, 0.61, 0.56);
uniform bool world_space = true;
uniform int pattern = 0;
uniform float tile = 0.5;
uniform float grain = 0.0;
uniform float grime = 0.5;
uniform float drips = 0.0;
uniform float holes = 0.0;
uniform float moss = 0.0;
uniform float metallic = 0.0;
uniform float roughness = 0.92;
uniform float rust = 0.0;
uniform float pixel_size = 0.0;  // côté d'un pixel de la texture (m), comme la roche des blocs ; 0 : lisse
uniform float mottle = 1.0;  // marbrure de fond et nuance des carreaux (0 : surface unie, propre)
uniform float speckle = 0.0;  // écart de teinte d'un pixel à l'autre
uniform float joints = 1.0;  // force des joints du carrelage (0 en graphismes moyens)
uniform vec3 stripe : source_color = vec3(0.03, 0.03, 0.035);  // bandes sombres du motif « danger »
uniform vec3 rust_color : source_color = vec3(0.36, 0.17, 0.07);
uniform vec3 moss_color : source_color = vec3(0.24, 0.3, 0.1);
// @rock_uniforms

varying vec3 pos;
varying vec3 nrm;

float hash(vec3 q) {
	q = fract(q * 0.3183099 + 0.1);
	q *= 17.0;
	return fract(q.x * q.y * q.z * (q.x + q.y + q.z));
}

// Bruit de valeur : hash() aux huit coins du cube, mêlés. Ils se partagent leurs facteurs, un par axe et par côté (a, b),
// calculés une seule fois : moitié moins d'opérations, pour le même bruit.
float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec3 a = fract(i * 0.3183099 + 0.1) * 17.0;
	vec3 b = fract((i + 1.0) * 0.3183099 + 0.1) * 17.0;
	vec4 u = vec4(a.x, b.x, a.x, b.x);
	vec4 v = vec4(a.y, a.y, b.y, b.y);
	vec4 p = u * v;
	vec4 s = u + v;
	vec4 z = mix(fract(p * a.z * (s + a.z)), fract(p * b.z * (s + b.z)), f.z);
	vec2 y = mix(z.xy, z.zw, f.y);
	return mix(y.x, y.y, f.x);
}

float fbm(vec3 x) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 5; k++) {
		v += a * noise(x);
		x *= 2.03;
		a *= 0.5;
	}
	return v;
}

// smoothstep(lo, hi, fbm(x)), sans les octaves inutiles : celles qui restent valent ensemble moins de a - 0,031 ; si elles ne
// peuvent plus atteindre lo, il n'y a pas de tache ici. Deux octaves suffisent le plus souvent à le savoir.
float blot(vec3 x, float lo, float hi) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 5; k++) {
		v += a * noise(x);
		if (v + a - 0.03125 <= lo) {
			return 0.0;
		}
		x *= 2.03;
		a *= 0.5;
	}
	return smoothstep(lo, hi, v);
}

// Joint (0 à 1) sur les multiples de step, moyenné sur l'empreinte du pixel : de loin, de biais ou en rendu
// réduit, les joints se fondent en une teinte à peine plus sombre au lieu de s'empiler en bandes noires.
const float JOINT = 0.03;  // largeur du joint, en fraction du carreau
float joint_sum(float x) { return floor(x) + min(fract(x) / JOINT, 1.0); }  // primitive du motif, ÷ JOINT
float line(float v, float step) {
	float x = v / step + JOINT * 0.5;
	float w = fwidth(x) + 1e-4;
	return (joint_sum(x + 0.5 * w) - joint_sum(x - 0.5 * w)) * JOINT / w * joints;
}

// Valeur s (0 à 1) d'un motif en pixels, ramenée à n paliers francs, le bord tramé d'un pixel à l'autre : des
// taches de pixel art, sans dégradé. Lisse sans pixels.
float steps(float s, float n, vec3 p) {
	if (pixel_size <= 0.0) {
		return s;
	}
	return clamp(floor(s * n + 0.05 + 0.9 * hash(p * 3.17 + 1.3)) / n, 0.0, 1.0);
}

// @rock_functions

void vertex() {
	if (world_space) {
		pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	} else {
		pos = VERTEX;
		nrm = NORMAL;
	}
	// @rock_vertex
}

void fragment() {
	vec3 an = abs(nrm);
	vec3 sp = pos;  // point de la texture
	if (pixel_size > 0.0) {
		// Centre du pixel, pris juste sous la face (sinon elle tomberait entre deux couches) : tout le motif, taches
		// comprises, est fait de carrés calés sur le monde.
		sp = (floor((pos - nrm * 0.5 * pixel_size) / pixel_size) + 0.5) * pixel_size;
	}
	// @rock_pixel
	vec3 c = tint;
	bool vertical = an.y < 0.5;
	// u le long de la face, v vers le haut (au sol et au plafond : x et z).
	vec2 uv = vertical ? vec2(an.x > an.z ? sp.z : sp.x, sp.y) : sp.xz;
	// Chaque motif ne se calcule que si sa surface en a (force non nulle) : c'est le plus lourd de l'image.
	float shade = 1.0;
	if (mottle > 0.0) {
		shade = mix(1.0 - 0.15 * mottle, 1.0 + 0.1 * mottle, steps(fbm(sp * 0.3), 4.0, sp));
	}
	shade *= 1.0 + speckle * (hash(sp * 7.31 + 2.0) - 0.5);
	float metal = metallic;
	float rough = roughness;
	if (pattern == 1) {
		// Carrelage : une nuance par carreau, joints sombres.
		shade *= mix(1.0 - 0.14 * mottle, 1.0 + 0.06 * mottle, hash(vec3(floor(uv / tile), 3.0)));
		if (pixel_size > 0.0) {
			// Joint d'un pixel de large, la première rangée de chaque carreau.
			vec2 f = fract(uv / tile);
			shade *= 1.0 - 0.35 * joints * float(min(f.x, f.y) < pixel_size / tile);
		} else {
			shade *= 1.0 - 0.55 * max(line(uv.x, tile), line(uv.y, tile));
		}
	} else if (pattern == 2) {
		// Tissu : trame croisée discrète.
		shade *= 0.94 + 0.06 * (noise(vec3(uv.x * 160.0, uv.y * 5.0, 1.0)) + noise(vec3(uv.x * 5.0, uv.y * 160.0, 2.0)) - 1.0);
	} else if (pattern >= 3) {
		vec3 base = tint;
		// Rang du pixel sur la face (motifs en pixels).
		vec2 pix = pixel_size > 0.0 ? floor(uv / pixel_size) : floor(uv / 0.02);
		if (pattern == 3) {
			// Métal brossé : en pixels, une strie par rangée.
			shade *= pixel_size > 0.0 ? 0.94 + 0.08 * hash(vec3(floor(pix.x / 6.0), pix.y, 4.0))
				: 0.92 + 0.08 * noise(vec3(uv.x * 2.0, uv.y * 220.0, 4.0));
		} else if (pattern == 4) {
			if (pixel_size > 0.0) {
				// Tôle larmée en pixels : une barre en diagonale par carreau de 4 × 4, orientée en alternance.
				vec2 cell = floor(pix / 4.0);
				vec2 l = pix - cell * 4.0;
				bool up = mod(cell.x + cell.y, 2.0) < 1.0;
				shade *= (up ? l.x == l.y : l.x == 3.0 - l.y) ? 1.16 : 0.9;
			} else {
				// Tôle larmée : reliefs allongés, orientés en alternance à ±45°.
				vec2 cell = uv / 0.05;
				vec2 f = fract(cell) - 0.5;
				float a = mod(floor(cell.x) + floor(cell.y), 2.0) < 1.0 ? 0.785 : -0.785;
				f = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * f;
				shade *= 0.8 + 0.3 * (1.0 - smoothstep(0.1, 0.16, length(f * vec2(0.3, 1.0))));
			}
		} else if (pattern == 5) {
			// Carcasse de machine : panneaux de tile m, joint d'un pixel sombre, un rivet clair près de chaque coin.
			float n = max(floor(tile / max(pixel_size, 0.02) + 0.5), 4.0);
			vec2 l = pix - floor(pix / n) * n;
			if (min(l.x, l.y) < 0.5) {
				shade *= 0.62;
			} else if ((l.x == 1.0 || l.x == n - 1.0) && (l.y == 1.0 || l.y == n - 1.0)) {
				shade *= 1.3;
			}
		} else {
			// Bandes « danger » en escalier : la teinte et des bandes sombres, à 45°, larges de 3 pixels.
			base = mod(floor((pix.x + pix.y) / 3.0), 2.0) < 1.0 ? tint : stripe;
		}
		// Rouille, qui rend le métal mat : par paliers en pixels.
		float r = rust > 0.0 ? rust * steps(blot(sp * 3.0 + 7.0, 0.5, 0.68), 2.0, sp + 13.0) : 0.0;
		c = mix(base, rust_color, r);
		metal *= 1.0 - r;
		rough = mix(rough, 1.0, r);
	}
	if (pattern < 3) {
		c = tint;
	}
	// Stries de planches (roche), coulures sous les arêtes, trous de banche. En pixels (salle), taches plus rares : seuils relevés.
	float rare = pixel_size > 0.0 ? 1.0 : 0.0;
	if (grain > 0.0) {
		shade *= 1.0 - grain * 0.5 * noise(vec3(uv.x * 70.0, uv.y * 1.5, 3.7));
	}
	if (vertical) {
		if (drips > 0.0) {
			shade *= 1.0 - drips * 0.45 * steps(blot(vec3(uv.x * 6.0, uv.y * 0.12, 9.0), 0.5 + 0.12 * rare, 0.8 + 0.06 * rare), 2.0, sp + 3.0);
		}
		if (holes > 0.0) {
			float d = length((fract(uv / holes + 0.5) - 0.5) * holes);
			shade *= 1.0 - (pixel_size > 0.0 ? 0.22 * float(d < pixel_size * 0.6) : 0.6 * (1.0 - smoothstep(0.015, 0.025, d)));  // en pixels : discrets
		}
	}
	// Taches d'humidité et piqûres sombres.
	if (grime > 0.0) {
		shade *= 1.0 - grime * 0.6 * steps(blot(sp * vec3(1.1, 0.3, 1.1), 0.45 + 0.12 * rare, 0.8 + 0.06 * rare), 2.0, sp + 5.0);
		shade *= 1.0 - grime * 0.3 * steps(blot(sp * 4.0 + 5.0, 0.6 + 0.1 * rare, 0.75 + 0.07 * rare), 1.0, sp + 7.0);
	}
	c *= shade;
	if (moss > 0.0) {
		float m = moss * smoothstep(0.4, 0.9, nrm.y) * blot(sp * 1.7 + 11.0, 0.42, 0.58);
		c = mix(c, moss_color * (0.7 + 0.6 * noise(sp * 25.0)), m);
	}
	ROUGHNESS = rough;
	METALLIC = metal;
	if (use_vertex) {
		c *= COLOR.rgb;
	}
	// @rock_fringes
	ALBEDO = c;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	// Lumière douce, sans paliers (ils dessinaient des anneaux autour des lampes) : la courbe relève les
	// pénombres comme avant mais s'éteint en douceur au bord de la portée.
	float l = ndl * ATTENUATION;
	DIFFUSE_LIGHT += l * 1.25 / (l + 0.25) * LIGHT_COLOR / PI;
	float s = pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 40.0) * l;
	SPECULAR_LIGHT += s * (1.0 - ROUGHNESS) * LIGHT_COLOR / PI;
}
"""

const POST := """
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float vignette = 0.5;
uniform float aberration = 0.006;
uniform float grain = 0.035;
uniform float desat = 0.0;  // manque d'eau (Needs) : couleurs qui s'en vont
uniform float blur = 0.0;  // flou passager de tout l'écran
uniform float edge_blur = 0.0;  // flou qui reste sur les bords de la vue

void fragment() {
	vec2 d = SCREEN_UV - 0.5;
	vec2 off = d * aberration * length(d) * 4.0;  // franges seulement vers les bords
	vec3 c = vec3(texture(screen, SCREEN_UV + off).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV - off).b);
	float r = (blur + edge_blur * smoothstep(0.2, 0.65, length(d * vec2(1.0, 0.75)))) * 0.012;
	if (r > 0.0005) {
		c = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.7854;
			c += texture(screen, SCREEN_UV + vec2(cos(a), sin(a)) * r * vec2(0.5625, 1.0)).rgb * 0.1;
		}
		c += texture(screen, SCREEN_UV).rgb * 0.2;
	}
	c = mix(c, vec3(dot(c, vec3(0.299, 0.587, 0.114))), desat);
	c *= 1.0 - vignette * smoothstep(0.25, 0.85, length(d * vec2(1.0, 0.75)));
	c += (fract(sin(dot(SCREEN_UV * 1000.0 + TIME, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * grain;
	COLOR = vec4(c, 1.0);
}
"""

## Pépite dorée du boss (BossNubs) : un fluide doré qui tourne lentement à l'intérieur (bruit déformé par lui-même,
## dans le repère de la pépite), terne : ombrage toon, sans éclat ni reflet.
const GOLD_NUB := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform vec3 deep : source_color = vec3(0.3, 0.18, 0.03);
uniform vec3 shine : source_color = vec3(0.78, 0.56, 0.14);
varying vec3 p;

void vertex() {
	p = VERTEX;
}

float hash(vec3 q) {
	return fract(sin(dot(q, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 q) {
	vec3 i = floor(q);
	vec3 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	float t = TIME * 0.5;
	vec3 q = p * 14.0;
	float a = noise(q + vec3(0.0, t, t * 0.7));
	float b = noise(q * 1.7 + vec3(t * 1.3, -t, 0.4) + a * 3.0);  // déformé par a : des volutes qui coulent
	float vein = smoothstep(0.42, 0.5, b) * (1.0 - smoothstep(0.5, 0.62, b));
	ALBEDO = mix(deep, shine, clamp(a * 0.6 + vein * 0.8, 0.0, 1.0));
	ROUGHNESS = 0.85;
}
"""

## Faisceau vertical de la plaque de pression (PressureTrial) : additif, plus dense sur ses bords (on y regarde à
## travers plus de lumière) et en bas, effacé vers le haut, parcouru d'ondes qui montent. strength : son éclat.
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.74, 0.2);
uniform float height = 10.0;
uniform float strength = 0.5;
varying float h;

void vertex() {
	h = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);  // 0 au sol, 1 en haut
}

void fragment() {
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	float fade = (1.0 - h) * (1.0 - h);
	float wave = 0.8 + 0.2 * sin(h * 18.0 - TIME * 4.0);
	ALBEDO = tint * strength * fade * wave * (0.2 + edge * edge);
}
"""


## Zones de chute au sol (RainCeiling, en MultiMesh) : carré rayé en biais d'une couleur vive, cadre plein, ajouté à
## la lumière du sol (le noir ne masque rien). Par instance (INSTANCE_CUSTOM) : x son éclat, y l'urgence (les bandes
## défilent plus vite).
const HAZARD := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.1, 0.05);
varying float k;
varying float rush;

void vertex() {
	k = INSTANCE_CUSTOM.x;
	rush = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	float frame = step(0.86, max(d.x, d.y));
	float band = step(0.5, fract((UV.x + UV.y) * 3.0 - TIME * (0.8 + 3.0 * rush)));
	ALBEDO = tint * k * max(frame, band * 0.6);
}
"""


## Lumière rouge qui descend d'un caisson sur sa zone (RainCeiling, en MultiMesh) : plus vive en haut, éclat par
## instance (INSTANCE_CUSTOM.x) ; height : hauteur du cône.
const CONE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.1, 0.05);
uniform float height = 9.0;
varying float h;
varying float k;

void vertex() {
	h = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);  // 0 au sol, 1 au caisson
	k = INSTANCE_CUSTOM.x;
}

void fragment() {
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = tint * k * (0.2 + 0.8 * h) * (0.12 + edge * edge) * 0.5;
}
"""


## Neige d'un écran sans signal (vue d'un joueur brouillée près du 0) : grain qui saute, lignes qui défilent ; amount
## règle son opacité (brouillage croissant pendant la montée).
const STATIC := """
shader_type canvas_item;
uniform float amount = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 cell = floor(UV * vec2(260.0, 96.0));
	float n = hash(cell + floor(TIME * 24.0));
	float line = 0.8 + 0.2 * sin(UV.y * 640.0 + TIME * 40.0);
	COLOR = vec4(vec3(n * line), amount);
}
"""
