class_name ControlShaders
extends RefCounted
## Matériaux de la salle de monitoring (ControlRoom). Écrans des bureaux (MONITOR) : un seul maillage en MultiMesh, le
## contenu dessiné en gros pixels par le shader d'après INSTANCE_CUSTOM (type, graine, teinte, vitesse) : courbe,
## journal, caméra, barres, clavier, voyants ; aucun rendu secondaire. Hologrammes (HOLO) : cubes aux arêtes vives,
## lignes de balayage, additifs. Rayon (BEAM) : pavé additif plus vif au cœur.

enum Kind { GRAPH, LOG, CAMERA, BARS, KEYS, LEDS }

const MONITOR := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform float gain = 1.0;
uniform float alert = 0.0;  // étage de boss : tout vire au rouge
varying flat vec4 data;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
void vertex() {
	data = INSTANCE_CUSTOM;
}
void fragment() {
	int kind = int(data.x * 8.0 + 0.5);
	float seed = data.y * 91.7;
	float t = TIME * (0.4 + data.w);
	vec3 tint = mix(vec3(0.25, 0.85, 1.0), vec3(0.3, 1.0, 0.5), step(0.4, data.z));
	tint = mix(tint, vec3(1.0, 0.62, 0.2), step(0.75, data.z));
	tint = mix(tint, vec3(1.0, 0.13, 0.1), alert);
	vec2 grid = vec2(40.0, 24.0);
	vec2 cell = floor(UV * grid);
	vec3 col = tint * 0.07;
	if (kind == 0) {  // courbe qui défile
		float x = cell.x + floor(t * 6.0);
		float h = 11.0 + 5.0 * sin(x * 0.31 + seed) + 4.0 * sin(x * 0.13 + seed * 2.0) + 2.0 * hash(vec2(x, seed));
		float y = grid.y - cell.y;
		col += tint * (abs(y - h) < 1.0 ? 1.0 : (y < h ? 0.16 : 0.0));
		col += tint * 0.08 * step(mod(cell.y, 6.0), 0.5);
	} else if (kind == 1) {  // journal : des lignes de longueurs inégales qui montent
		float row = floor(cell.y / 2.0) + floor(t * 2.0);
		float len = 6.0 + 30.0 * hash(vec2(row, seed));
		float on = step(1.0, mod(cell.y, 2.0)) * step(2.0, cell.x) * step(cell.x, len) * step(0.18, hash(vec2(cell.x, row + seed)));
		col += tint * on * (hash(vec2(row, seed + 3.0)) > 0.88 ? 1.3 : 0.6);
	} else if (kind == 2) {  // caméra : une salle en perspective, sa grille au milieu, de la neige
		vec2 p = abs(cell / grid - 0.5) * 2.0;
		float wall = max(p.x, p.y);
		float lum = wall < 0.45 ? 0.3 : 0.12 + 0.3 * step(p.y, p.x);
		lum += 0.35 * step(p.x, 0.2) * step(abs(cell.y / grid.y - 0.6), 0.1);
		lum *= 0.7 + 0.5 * hash(cell + floor(TIME * 9.0) + seed);
		lum += 0.35 * step(abs(cell.y - mod(t * 14.0 + seed, 40.0)), 0.6);
		col = mix(vec3(lum), tint * lum * 1.4, 0.55);
		col += vec3(0.9, 0.05, 0.02) * step(abs(cell.x - 36.0), 1.0) * step(abs(cell.y - 3.0), 1.0) * step(0.5, fract(TIME * 0.8 + seed));
	} else if (kind == 3) {  // barres
		float bar = floor(cell.x / 4.0);
		float h = 3.0 + 17.0 * abs(sin(seed + bar * 1.7 + floor(t * 3.0) * 0.35));
		col += tint * step(0.5, mod(cell.x, 4.0)) * step(grid.y - cell.y, h) * (0.35 + 0.45 * (grid.y - cell.y) / grid.y);
	} else if (kind == 4) {  // clavier : touches à peine rétroéclairées
		vec2 k = UV * vec2(14.0, 5.0);
		vec2 f = fract(k);
		float key = step(0.18, f.x) * step(0.2, f.y);
		col = vec3(0.012) + tint * key * (0.07 + 0.12 * step(0.9, hash(floor(k) + seed)));
	} else {  // voyants d'une baie de serveurs
		vec2 k = floor(UV * vec2(8.0, 22.0));
		vec2 f = fract(UV * vec2(8.0, 22.0));
		float led = step(0.3, f.x) * step(f.x, 0.7) * step(0.35, f.y) * step(f.y, 0.75);
		float on = step(0.45, hash(k + seed + floor(TIME * (1.0 + 5.0 * hash(k + seed)))));
		col = vec3(0.01) + led * on * mix(tint, vec3(1.0, 0.5, 0.1), step(0.85, hash(k.yx + seed)));
	}
	ALBEDO = col * gain * (0.94 + 0.06 * sin(TIME * 37.0 + seed));
}
"""

const HOLO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.25, 0.85, 1.0, 1.0);
uniform float strength = 1.0;
uniform float cells = 8.0;
varying vec3 at;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 e = abs(UV - 0.5) * 2.0;
	float edge = step(0.9, max(e.x, e.y));
	vec2 g = fract(UV * cells);
	float mesh_line = step(0.88, max(g.x, g.y)) * 0.22;
	float scan = 0.65 + 0.35 * step(0.5, fract(at.y * 9.0 - TIME * 1.4));
	float flick = 0.86 + 0.14 * sin(TIME * 43.0) * sin(TIME * 6.1 + at.x);
	ALBEDO = tint.rgb * 1.3;
	ALPHA = clamp((edge * 0.85 + mesh_line + 0.06) * scan * flick * strength, 0.0, 1.0);
}
"""

const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.25, 0.85, 1.0, 1.0);
uniform float strength = 1.0;
void fragment() {
	float core = 1.0 - abs(UV.x - 0.5) * 2.0;
	float run = 0.7 + 0.3 * step(0.5, fract(UV.y * 10.0 - TIME * 5.0));
	ALBEDO = tint.rgb * 1.6;
	ALPHA = clamp(core * run * strength * (0.85 + 0.15 * sin(TIME * 61.0)), 0.0, 1.0);
}
"""

static var _shaders := {}


static func make(code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	return m


static func holo(tint: Color, strength := 1.0, cells := 8.0) -> ShaderMaterial:
	var m := make(HOLO)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("cells", cells)
	return m


static func beam(tint: Color, strength := 1.0) -> ShaderMaterial:
	var m := make(BEAM)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("strength", strength)
	return m
