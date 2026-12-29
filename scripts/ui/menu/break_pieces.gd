class_name BreakPieces
extends RefCounted
## Morceaux d'un texte cassable (BreakItem) : le shader retire des blocs de pixels par cellules tirées au hasard ; le
## même tirage, refait ici en entiers (identique au GPU), dit quels blocs un coup retire. Leurs couleurs viennent d'un
## instantané du texte seul, rendu une fois au premier survol dans une petite vue hors écran.

const PIX_PER_FONT := 0.09  # taille d'un bloc de la cassure, en part de la taille de police
const CELLS := 3  # côté d'un morceau, en blocs
const SHADER := """
shader_type canvas_item;
uniform float damage = 0.0;
uniform float pix = 2.0;
uniform float cell = 6.0;
uniform vec2 origin = vec2(0.0);
varying vec2 lp;
void vertex() { lp = VERTEX + origin; }
float rnd(vec2 q) {
	// Cellules déformées (bords irréguliers), calculées au centre du bloc : la cassure suit la grille des blocs.
	vec2 p = q + vec2(sin(q.y * 4.5 / cell), cos(q.x * 3.5 / cell)) * cell * 0.3;
	ivec2 c = ivec2(floor(p / cell));
	uint x = (uint(c.x) * 73856093u) ^ (uint(c.y) * 19349663u);
	x ^= x >> 16u; x *= 2146121005u; x ^= x >> 15u; x *= 2221713035u; x ^= x >> 16u;
	return float(x & 65535u) / 65536.0;
}
void fragment() {
	if (rnd((floor(lp / pix) + 0.5) * pix) < damage) { COLOR.a = 0.0; }
}
"""
const M := 0xFFFFFFFF
static var _shader: Shader


## Matériau de la cassure pour c (origin : sa place dans le contrôle cassable, pour une ombre enfant).
static func material(pix: float, origin := Vector2.ZERO) -> ShaderMaterial:
	if not _shader:
		_shader = Shader.new()
		_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("damage", 0.0)  # sinon lu nul tant que jamais écrit
	mat.set_shader_parameter("pix", pix)
	mat.set_shader_parameter("cell", pix * CELLS)
	mat.set_shader_parameter("origin", origin)
	return mat


static func pix_of(b: Control) -> float:
	return maxi(2, roundi(b.get_theme_font_size("font_size") * PIX_PER_FONT))


## Instantané du texte (une fois) : même contrôle, recopié seul dans une vue transparente à sa taille.
static func snapshot(b: Control) -> void:
	if b.has_meta("break_snap") or b.size.x < 1.0 or b.size.y < 1.0:
		return
	b.set_meta("break_snap", true)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size = Vector2i(b.size.ceil())
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var clone := b.duplicate(0) as Control
	clone.material = null
	clone.position = Vector2.ZERO
	clone.scale = Vector2.ONE
	clone.rotation = 0.0
	clone.theme = _theme(b)  # la vue coupe l'héritage du thème du menu
	if b is Button:  # on frappe toujours un bouton survolé
		clone.add_theme_color_override("font_color", b.get_theme_color("font_hover_color"))
	for c in clone.get_children():
		if c is CanvasItem:
			c.material = null
			c.use_parent_material = false
	vp.add_child(clone)
	b.add_child(vp)
	for i in 2:
		await RenderingServer.frame_post_draw
	if is_instance_valid(b) and is_instance_valid(vp):
		b.set_meta("break_mask", vp.get_texture().get_image())
		vp.queue_free()


static func _theme(n: Node) -> Theme:
	while n:
		if n is Control and n.theme:
			return n.theme
		n = n.get_parent()
	return null


## Blocs du texte dont le tirage tombe dans [from, to) : [centre local, couleur]. Vide sans instantané.
static func removed(b: Control, from: float, to: float) -> Array:
	var img: Image = b.get_meta("break_mask") if b.has_meta("break_mask") else null
	if not img:
		return []
	var pix := pix_of(b)
	var out := []
	for j in floori(img.get_height() / pix):
		for i in floori(img.get_width() / pix):
			var q := (Vector2(i, j) + Vector2(0.5, 0.5)) * pix
			var c := img.get_pixelv(Vector2i(q))
			if c.a < 0.5:
				continue
			var r := rnd(q, pix * CELLS)
			if r >= from and r < to:
				c.a = 1.0
				out.append([q, c])
	return out


## Le tirage du shader, en entiers sur 32 bits.
static func rnd(q: Vector2, cell: float) -> float:
	var p := q + Vector2(sin(q.y * 4.5 / cell), cos(q.x * 3.5 / cell)) * cell * 0.3
	var x := _mul(floori(p.x / cell) & M, 73856093) ^ _mul(floori(p.y / cell) & M, 19349663)
	x ^= x >> 16
	x = _mul(x, 2146121005)
	x ^= x >> 15
	x = _mul(x, 2221713035)
	x ^= x >> 16
	return float(x & 0xFFFF) / 65536.0


## Produit modulo 2³², en deux moitiés pour ne jamais dépasser 64 bits.
static func _mul(a: int, k: int) -> int:
	return (a * (k & 0xFFFF) + (((a * (k >> 16)) & 0xFFFF) << 16)) & M
