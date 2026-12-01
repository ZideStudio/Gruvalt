class_name CelShading
extends RefCounted
## Cel shading de la DA, en complément de l'éclairage en paliers du shader de surface (ArtStyle) : contours
## encrés sur toutes les arêtes (post-traitement) et ombrage toon intégré pour les aplats de MineFloor.material().

static var _hover: ShaderMaterial

const OUTLINE_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec3 ink : source_color = vec3(0.03, 0.03, 0.04);
uniform float thickness = 1.5;  // pixels
uniform float depth_edge = 0.05;  // saut de profondeur relatif qui fait un contour
uniform float normal_edge = 0.4;  // écart de normales qui fait un contour (arête)
uniform float fade = 30.0;  // les contours s'effacent jusqu'à cette distance (m)

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);  // quad plein écran
}

float view_depth(vec2 uv, mat4 inv_proj) {
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = thickness / VIEWPORT_SIZE;
	float d = view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 n = texture(normal_tex, SCREEN_UV).xyz * 2.0 - 1.0;
	vec2 offs[4] = vec2[](vec2(px.x, 0.0), vec2(-px.x, 0.0), vec2(0.0, px.y), vec2(0.0, -px.y));
	float edge = 0.0;
	for (int k = 0; k < 4; k++) {
		vec2 uv = SCREEN_UV + offs[k];
		edge = max(edge, smoothstep(normal_edge * 0.7, normal_edge * 1.3, 1.0 - dot(n, texture(normal_tex, uv).xyz * 2.0 - 1.0)));
	}
	// Seuils adoucis (smoothstep) : une arête tout juste au seuil s'estompe au lieu de clignoter d'une image à l'autre.
	// Saut de profondeur : sur un plan, 1/profondeur varie linéairement à l'écran, sa dérivée seconde est nulle.
	// Un simple écart entre voisins encrait le sol vu de biais (accroupi, au loin, d'autant plus en rendu réduit).
	vec2 c = (floor(FRAGCOORD.xy) + 0.5) / VIEWPORT_SIZE;
	vec2 t = max(round(thickness), 1.0) / VIEWPORT_SIZE;  // pixels entiers : voisins symétriques
	float iz = 1.0 / d;
	float bx = 1.0 / view_depth(c + vec2(t.x, 0.0), INV_PROJECTION_MATRIX) + 1.0 / view_depth(c - vec2(t.x, 0.0), INV_PROJECTION_MATRIX);
	float by = 1.0 / view_depth(c + vec2(0.0, t.y), INV_PROJECTION_MATRIX) + 1.0 / view_depth(c - vec2(0.0, t.y), INV_PROJECTION_MATRIX);
	edge = max(edge, smoothstep(depth_edge * 0.6, depth_edge * 1.6, max(abs(bx - 2.0 * iz), abs(by - 2.0 * iz)) / iz));
	// Écrit à la profondeur de la scène, testé : une vitre des salles voisines (qui écrit la sienne) le masque.
	DEPTH = texture(depth_tex, SCREEN_UV).r * 1.001;
	ALBEDO = ink;
	ALPHA = edge * (1.0 - smoothstep(fade * 0.5, fade, d));
}
"""


## Contours : quad plein écran, détail de niveau 1 (toujours affiché) ; parent : un autre monde que celui du jeu
## (le cratère vert du 0, rendu à part).
static func outlines(w: MineFloor, parent: Node = null) -> void:
	var sh := Shader.new()
	sh.code = OUTLINE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = Material.RENDER_PRIORITY_MAX  # après les vitres
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.extra_cull_margin = 16384.0  # jamais écarté : sa position à l'écran ne dépend pas du nœud
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else w).add_child(mi)
	w.look.detail(mi, 1)


## Contour blanc de survol (coque inversée), en material_overlay sur les maillages visés.
static func hover() -> ShaderMaterial:
	if _hover == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, cull_front;\n" \
			+ "void vertex() { VERTEX += NORMAL * 0.012; }\nvoid fragment() { ALBEDO = vec3(1.0); }\n"
		_hover = ShaderMaterial.new()
		_hover.shader = sh
	return _hover


## Aplats de MineFloor.material() : ombrage toon de Godot (lumière en deux tons nets, sans reflet) en DA.
static func toon(m: StandardMaterial3D) -> void:
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 0.15  # en toon, la rugosité règle la douceur de la transition
