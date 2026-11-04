class_name Mirror
extends Node3D
## Faux miroir (face avant = +z local), sans second rendu : une vitre sale et floue qui laisse deviner la
## cabine, et la silhouette floue du joueur. Le reflet d'un œil apparaît sur le miroir au pied de sa
## perpendiculaire, et un corps s'y projette à moitié de sa taille, quelle que soit la distance.

const RANGE := 3.0  # au-delà, la silhouette s'est effacée

const SHADER := """
shader_type spatial;

uniform vec2 size = vec2(0.9, 1.4);
uniform vec3 viewer = vec3(0.0, 0.0, 1.0);
uniform float presence = 0.0;

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 x) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * noise(x);
		x *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * size;  // mètres, origine au centre, y vers le haut
	// Cabine devinée : plafond éclairé en haut, plancher sombre en bas, parois en bandes douces.
	float h = UV.y;
	vec3 c = mix(vec3(0.72, 0.75, 0.77), vec3(0.3, 0.31, 0.32), smoothstep(0.1, 0.95, h));
	c *= 0.9 + 0.1 * sin(p.x * 9.0 + 1.3);
	// Silhouette floue du joueur, d'autant plus floue qu'il est loin.
	float blur = 0.04 + 0.06 * viewer.z;
	vec2 head = vec2(viewer.x, viewer.y + 0.02);
	float dh = length((p - head) * vec2(1.0, 0.8)) - 0.075;
	float db = max(abs(p.x - viewer.x) - 0.12, p.y - (viewer.y - 0.12));
	float body = max(1.0 - smoothstep(-blur, blur, dh), 1.0 - smoothstep(-blur, blur, db));
	c = mix(c, vec3(0.1, 0.1, 0.11), 0.75 * presence * body);
	// Saleté : voile de traces, piqûres, tain rongé sur les bords.
	float smudge = smoothstep(0.4, 0.75, fbm(p * 6.0));
	c = mix(c, vec3(0.74, 0.73, 0.69), 0.35 * smudge);
	c *= 1.0 - 0.5 * smoothstep(0.7, 0.85, fbm(p * 40.0 + 3.0));
	float edge = min(min(UV.x, 1.0 - UV.x) * size.x, min(UV.y, 1.0 - UV.y) * size.y);
	c *= mix(0.5, 1.0, smoothstep(0.0, 0.08, edge - 0.03 * noise(p * 30.0)));
	ALBEDO = c * 0.85;
	EMISSION = c * 0.15;  // un miroir renvoie la lumière : il ne doit pas tomber dans le noir
	ROUGHNESS = 0.25 + 0.4 * smudge;
}
"""

var _mat := ShaderMaterial.new()


func setup(size: Vector2) -> void:
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_mat.set_shader_parameter("size", size)
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = _mat
	add_child(mi)


## Seul calcul par image : la position de l'œil du joueur dans le repère du miroir.
func _process(_delta: float) -> void:
	var main := get_viewport().get_camera_3d()
	var eye := to_local(main.global_position) if main else Vector3(0, 0, RANGE)
	var near := eye.z > 0.0 and eye.length() < RANGE
	_mat.set_shader_parameter("presence", clampf(1.0 - eye.z / RANGE, 0.0, 1.0) if near else 0.0)
	_mat.set_shader_parameter("viewer", eye)
