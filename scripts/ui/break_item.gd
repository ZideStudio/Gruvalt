class_name BreakItem
## Entrée de menu « cassable » : un premier clic entame le texte (des morceaux manquent), un second le casse pour de
## bon et déclenche l'action. Entamée, elle se régénère au bout de 2 s.

const REGEN_AFTER := 2.0
const HALF := 0.35  # part de morceaux manquants au premier clic
const SHADER := """
shader_type canvas_item;
uniform float damage = 0.0;
varying vec2 lp;
float h(vec2 c) { return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { lp = VERTEX; }
void fragment() {
	// Morceaux irréguliers : cellules déformées, retirées selon leur tirage.
	vec2 p = lp + vec2(sin(lp.y * 0.9), cos(lp.x * 0.7)) * 1.5;
	float r = h(floor(p / 5.0));
	if (r < damage) { COLOR.a = 0.0; }
}
"""
static var _shader: Shader


## Remplace l'action directe d'un bouton par le cycle des deux clics.
static func attach(b: Button, fn: Callable, menu: PauseMenu) -> void:
	if not _shader:
		_shader = Shader.new()
		_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	b.material = mat
	for c in b.get_children():
		if c is Label:  # ombre portée : mêmes morceaux manquants
			c.use_parent_material = true
	var state := {"cracked": false, "done": false, "gen": 0}
	b.pressed.connect(func():
		if state.done:
			return
		if not state.cracked:
			state.cracked = true
			state.gen += 1
			menu.world.sfx.ui("hit_1", -3.0)
			_dmg(b, HALF, 0.08)
			_jolt(b)
			var gen: int = state.gen
			b.create_tween().tween_interval(REGEN_AFTER).finished.connect(func():
				if state.cracked and not state.done and state.gen == gen:
					state.cracked = false
					_dmg(b, 0.0, 0.4)
					_pop(b))
		else:
			state.done = true
			menu.world.sfx.ui("break", -6.0)
			_dmg(b, 1.0, 0.2)
			_shards(b, menu)
			b.create_tween().tween_interval(0.25).finished.connect(fn))


static func _dmg(b: Button, v: float, t: float) -> void:
	var mat := b.material as ShaderMaterial
	var cur = mat.get_shader_parameter("damage")
	var from: float = cur if cur != null else 0.0
	b.create_tween().tween_method(func(d: float): mat.set_shader_parameter("damage", d), from, v, t)


## Secousse du texte au coup.
static func _jolt(b: Button) -> void:
	b.pivot_offset = Vector2(0, b.size.y / 2)
	var t := b.create_tween()
	t.tween_property(b, "rotation", 0.03, 0.04)
	t.tween_property(b, "rotation", -0.02, 0.05)
	t.tween_property(b, "rotation", 0.0, 0.06)


## Rebond d'échelle à la régénération.
static func _pop(b: Button) -> void:
	b.pivot_offset = Vector2(0, b.size.y / 2)
	var t := b.create_tween()
	t.tween_property(b, "scale", Vector2.ONE * 1.1, 0.12)
	t.tween_property(b, "scale", Vector2.ONE, 0.15)


static func _shards(b: Button, menu: PauseMenu) -> void:
	var c: Color = b.get_theme_color("font_color")
	var r := b.get_global_rect()
	for i in 14:
		menu.cursor.burst(r.position + Vector2(randf() * r.size.x, randf() * r.size.y), c, 1, 40.0)
