class_name WindowGlass
extends RefCounted
## Verres des fenêtres. Vitre des salles voisines : embuée, elle noie ce qu'il y a derrière dans un voile flou ;
## on devine l'écran voisin, guère le reste (ni le détail d'un joueur). Buée texturée hors alpha, uniforme en
## alpha. Verre sans tain : sombre et brillant, pour les fenêtres sur mur plein.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D mist : source_color, filter_linear_mipmap, repeat_enable;
uniform bool art = false;
uniform float blur = 2.4;  // flou minimal, en niveaux de mipmap d'une image de 360 lignes

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Buée fixée au monde, le long du mur (uniforme en alpha). Le flou suit la résolution : même angle à l'écran
	// en 720 lignes qu'en natif. Un voile clair mange les contrastes ; seul ce qui est vif (l'écran voisin) perce.
	vec4 g = art ? texture(mist, vec2(wpos.z, -wpos.y) * 0.4) : vec4(0.62, 0.66, 0.68, 0.78);
	float lod = blur + g.a + log2(max(VIEWPORT_SIZE.y, 360.0) / 360.0);
	vec3 behind = textureLod(screen_tex, SCREEN_UV, lod).rgb;
	vec3 glow = textureLod(screen_tex, SCREEN_UV, lod + 2.0).rgb;
	float lum = dot(behind, vec3(0.3, 0.59, 0.11));
	float pierce = smoothstep(0.35, 0.95, lum);
	vec3 veil = g.rgb * (0.18 + 0.45 * dot(glow, vec3(0.3, 0.59, 0.11)));
	ALBEDO = mix(veil, behind, mix(0.08, 0.6, pierce) * (1.4 - g.a));
}
"""

static var _frosted: ShaderMaterial
static var _dark: StandardMaterial3D


static func frosted(w: MineFloor) -> ShaderMaterial:
	if _frosted == null:
		var sh := Shader.new()
		sh.code = SHADER
		_frosted = ShaderMaterial.new()
		_frosted.shader = sh
		_frosted.set_shader_parameter("mist", _mist())
	w.look.styled(_frosted)
	return _frosted


static func dark() -> StandardMaterial3D:
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color(0.03, 0.035, 0.045)
		_dark.metallic = 0.9
		_dark.roughness = 0.06
	return _dark


## Buée : un voile presque partout, des coulures plus claires qui descendent, quelques gouttes.
static func _mist() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for y in 128:
		for x in 128:
			img.set_pixel(x, y, Color(0.62, 0.66, 0.68, 0.74 + rng.randf() * 0.08))
	for k in 26:
		var x := rng.randi_range(0, 127)
		var y0 := rng.randi_range(0, 100)
		for y in range(y0, mini(y0 + rng.randi_range(10, 40), 128)):
			if rng.randf() < 0.1:
				x = posmod(x + 1, 128)
			for dx in [-1, 0, 1]:
				var px := img.get_pixel(posmod(x + dx, 128), y)
				px.a = clampf(px.a - (0.3 if dx == 0 else 0.12), 0.35, 0.9)
				img.set_pixel(posmod(x + dx, 128), y, px)
	for k in 90:
		var c := Vector2i(rng.randi_range(0, 127), rng.randi_range(0, 127))
		var px := img.get_pixel(c.x, c.y)
		px.a = clampf(px.a - 0.25, 0.35, 0.9)
		img.set_pixel(c.x, c.y, px)
	return ImageTexture.create_from_image(img)
