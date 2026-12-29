class_name HologramFire
extends RefCounted
## Feu d'un hologramme : gagnant du classement, ou bonus de salle en cours chez lui (Holograms). Fonctions de shader
## ajoutées à la projection (HologramShader.PROJECTION), à sa teinte, en pixels de la même grille que son corps. Chaque
## pixel cherche la silhouette (corps, outil, Roombot) sous lui et sur ses côtés : sa distance donne le ton (presque
## blanc au ras du corps, sombre aux pointes), un bruit qui monte découpe les langues et les fait onduler. Le bruit est
## ancré au corps, en mètres : il ne glisse pas quand notre caméra tourne. Quelques braises se détachent et s'éteignent
## au-dessus de la tête. fire (0 à 1) règle la hauteur, jamais l'opacité : le feu sort du corps et y rentre.

const FLAME := 0.5  ## m, les plus hautes langues au-dessus de la silhouette
const AURA := 0.16  ## m, épaisseur du feu sur les flancs
const EMBERS := 0.5  ## m au-dessus de la tête, où s'éteint la dernière braise
const ROOM := 0.9  ## m de plus au carré de la projection : le feu au-dessus d'un outil levé
const SCALE := Vector2(0.6, 1.6)  ## bornes de l'échelle de la tête par rapport à celle du milieu du corps (tout près)
const TILT := 0.25  ## part du haut de l'écran dans la direction des langues : vues de dessus, elles montent encore

const CODE := """
uniform vec4 tint : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float fire = 0.0;
uniform float flame = 0.5;
uniform float aura = 0.16;
uniform float embers = 0.5;
uniform vec2 mid = vec2(0.5, 0.5);  // milieu du corps (UV de l'écran)
uniform vec2 rise = vec2(0.0, -1.0);  // un mètre vers le haut, en hauteurs d'écran
uniform float meter = 1.0;  // un mètre de face, en hauteurs d'écran
uniform float foot = -0.9;  // pieds et sommet de la tête à l'écran, en m depuis mid
uniform float crown = 0.9;
uniform bool slab = false;  // un bloc sous ses pieds (HologramSlabs) : lui ne brûle pas
const int STEPS = 10;
const float CUT = 0.56;  // part de flame que le bruit creuse au plus entre deux langues
const float PLUME = 0.6;  // creux moins profonds dans l'axe du corps : le feu y monte plus haut
const float LEAN = 0.16;  // m, ondulation d'une langue
const vec2 LANE = vec2(0.13, 0.35);  // m, couloir d'une braise et écart entre deux
const float DENSITY = 0.4;

float fire_hash(ivec2 c) {
	uint n = (uint(c.x) * 1597334677u) ^ (uint(c.y) * 3812015801u);
	n = (n ^ (n >> 15u)) * 2654435769u;
	return float(n >> 16u) / 65535.0;
}

float fire_noise(vec2 p) {
	ivec2 c = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(fire_hash(c), fire_hash(c + ivec2(1, 0)), f.x),
		mix(fire_hash(c + ivec2(0, 1)), fire_hash(c + ivec2(1, 1)), f.x), f.y);
}

bool fire_hit(vec2 from, vec2 path, float t) {
	return textureLod(px, from + path * t, 0.0).a > 0.5;
}

// Quatre tons francs selon ce qu'il reste de la langue (v).
vec4 fire_tone(float v) {
	if (v <= 0.0) {
		return vec4(0.0);
	}
	if (v < 0.16) {
		return vec4(tint.rgb * 0.7, 0.6);
	}
	if (v < 0.38) {
		return vec4(tint.rgb * 1.35, 0.8);
	}
	if (v < 0.62) {
		return vec4(mix(tint.rgb, vec3(1.0), 0.3) * 1.6, 0.9);
	}
	return vec4(mix(tint.rgb, vec3(1.0), 0.7) * 1.9, 0.95);
}

// Une braise au point (x, h), en m : son couloir et sa vitesse tirés au hasard, plus petite en montant.
float fire_ember(float x, float h) {
	int lane = int(floor(x / LANE.x));
	if (lane < -3 || lane > 2 || h < max(crown - 0.6, foot) || h > crown + embers) {
		return 0.0;
	}
	float r = fire_hash(ivec2(lane, int(seed)));
	float y = h - TIME * mix(0.5, 1.0, r) + r * 10.0;
	int row = int(floor(y / LANE.y));
	float pick = fire_hash(ivec2(lane + int(seed) * 8, row));
	float own = fract(pick * 57.0);
	float k = (h - crown + 0.6) / (0.6 + embers * (0.5 + 0.5 * own));
	if (pick > DENSITY * fire || k > 1.0) {
		return 0.0;
	}
	vec2 at = (vec2(float(lane), float(row)) + 0.5) * LANE;
	at.x += sin(h * 9.0 + own * TAU) * LANE.x * 0.25;
	float side = max(mix(0.022, 0.008, k), 0.5 * texel.y / meter);  // un pixel au moins, de loin aussi
	return max(abs(x - at.x), abs(y - at.y)) < side ? 0.95 : 0.0;
}

// Couleur et opacité du feu en uv ; body : opacité du corps à ce pixel.
vec4 blaze(vec2 uv, float body) {
	vec2 at = (floor(uv / texel) + 0.5) * texel;
	vec2 wide = vec2(texel.x / texel.y, 1.0);  // des hauteurs d'écran aux UV
	vec2 side = vec2(-rise.y, rise.x) / length(rise) * meter;
	vec2 p = (at - mid) / wide;
	float x = dot(p, side) / dot(side, side);
	float h = dot(p, rise) / dot(rise, rise);
	float ember = fire_ember(x, h);
	if (ember > 0.0) {
		return vec4(mix(tint.rgb, vec3(1.0), 0.6) * 1.9, ember);
	}
	if (slab && (h < foot || abs(x) > 0.5)) {
		return vec4(0.0);
	}
	float n = fire_noise(vec2(x * 8.0 + seed, h * 5.0 - TIME * 6.5)) * 0.65
		+ fire_noise(vec2(x * 17.0 - seed, h * 11.0 - TIME * 22.0)) * 0.35;
	n = smoothstep(0.2, 0.8, n);
	if (body > 0.5) {  // devant le corps : de légères langues qui le laissent lire
		return vec4(mix(tint.rgb, vec3(1.0), 0.3) * 1.6, n < 0.3 * fire ? 0.35 : 0.0);
	}
	float top = 1.0 - CUT * n * mix(PLUME, 1.0, smoothstep(0.0, 0.4, abs(x)));  // part de flame atteinte ici
	float lean = (fire_noise(vec2(h * 3.0 - TIME * 3.0, x * 2.0 + seed)) - 0.5) * LEAN;
	vec2 low = -rise * flame * fire * wide;
	vec2 out_side = side * aura * fire * wide;
	vec2 paths[3] = { low + side * lean * fire * wide, low * 0.3 + out_side, low * 0.3 - out_side };
	float last = 0.0;
	for (int i = 0; i < STEPS && last < top; i++) {
		float t = pow((float(i) + 0.5) / float(STEPS), 1.25);  // des pas plus serrés près du corps
		for (int k = 0; k < 3; k++) {
			if (fire_hit(at, paths[k], t)) {
				for (int j = 0; j < 3; j++) {  // affiné : sinon des marches parallèles au corps
					float half_way = (last + t) * 0.5;
					if (fire_hit(at, paths[k], half_way)) {
						t = half_way;
					} else {
						last = half_way;
					}
				}
				return fire_tone(top - t);
			}
		}
		last = t;
	}
	return vec4(0.0);
}
"""


## Réglages du feu sur le matériau de la projection.
static func setup(m: ShaderMaterial) -> void:
	m.set_shader_parameter("flame", FLAME)
	m.set_shader_parameter("aura", AURA)
	m.set_shader_parameter("embers", EMBERS)


## Une image : strength, la force du feu (0 : éteint) ; mid, le milieu du corps, feet et top, ses pieds et le sommet de
## sa tête (global) ; slab, un bloc sous ses pieds.
static func aim(m: ShaderMaterial, cam: Camera3D, strength: float, mid: Vector3, feet: Vector3, top: Vector3, slab: bool) -> void:
	if strength <= 0.0 or cam.is_position_behind(mid):
		m.set_shader_parameter("fire", 0.0)
		return
	var screen := cam.get_viewport().get_visible_rect().size
	var up := cam.global_basis.y.normalized()
	var at := cam.unproject_position(mid)
	var near := clampf(_depth(cam, mid) / maxf(_depth(cam, top), 0.01), SCALE.x, SCALE.y)  # à l'échelle de la tête, plus proche vue de dessus
	var rise := (cam.unproject_position(mid + (Vector3.UP + up * TILT).normalized() * 0.1) - at) * near
	m.set_shader_parameter("fire", strength)
	m.set_shader_parameter("mid", at / screen)
	m.set_shader_parameter("rise", rise * 10.0 / screen.y)
	m.set_shader_parameter("meter", cam.unproject_position(mid + up * 0.1).distance_to(at) * near * 10.0 / screen.y)
	m.set_shader_parameter("foot", _height(cam, feet, mid, rise))
	m.set_shader_parameter("crown", _height(cam, top, mid, rise))
	m.set_shader_parameter("slab", slab)


static func _depth(cam: Camera3D, p: Vector3) -> float:
	return -cam.to_local(p).z


## Hauteur de p au-dessus de mid le long des langues (rise : 10 cm, en pixels), en m, telle qu'elle se voit à l'écran.
static func _height(cam: Camera3D, p: Vector3, mid: Vector3, rise: Vector2) -> float:
	if cam.is_position_behind(p):
		return p.y - mid.y
	return (cam.unproject_position(p) - cam.unproject_position(mid)).dot(rise) / rise.length_squared() * 0.1
