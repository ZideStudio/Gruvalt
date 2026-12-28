class_name BreakItem
## Entrée de menu « cassable » : chaque clic l'entame un peu plus (des morceaux manquent, quelques éclats tombent,
## le coup de pioche sonne plus lourd, la secousse grandit), le dernier la casse pour de bon (éclats projetés sur
## toute sa surface, poussière) et déclenche l'action. Coups : méta `break_hits` du bouton (HITS sinon). Entamée,
## elle se régénère au bout de 2 s.

const REGEN_AFTER := 2.0
const HITS := 2
const WORN := 0.7  # part de morceaux manquants juste avant le dernier coup
const SHARDS := 0.55  # éclats de la casse par pixel de largeur du texte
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
	var hits: int = maxi(2, b.get_meta("break_hits", HITS))
	var state := {"hits": 0, "done": false, "gen": 0}
	b.pressed.connect(func():
		if state.done:
			return
		state.hits += 1
		state.gen += 1
		var k: int = state.hits
		if k < hits:
			menu.world.sfx.ui("hit_%d" % clampi(k, 1, Sfx.HITS), -5.0 + 2.0 * k / hits)
			_dmg(b, WORN * k / (hits - 1), 0.08)
			_jolt(b, float(k) / (hits - 1))
			_chips(b, menu, k)
			var gen: int = state.gen
			b.create_tween().tween_interval(REGEN_AFTER).finished.connect(func():
				if state.hits > 0 and not state.done and state.gen == gen:
					state.hits = 0
					_dmg(b, 0.0, 0.4)
					_pop(b))
		else:
			state.done = true
			menu.world.sfx.ui("break", -6.0)
			_dmg(b, 1.0, 0.2)
			_shatter(b, menu)
			b.create_tween().tween_interval(0.3).finished.connect(fn))


static func _dmg(b: Button, v: float, t: float) -> void:
	var mat := b.material as ShaderMaterial
	var cur = mat.get_shader_parameter("damage")
	var from: float = cur if cur != null else 0.0
	b.create_tween().tween_method(func(d: float): mat.set_shader_parameter("damage", d), from, v, t)


## Secousse du texte au coup, plus forte à mesure (force : de 0 à 1).
static func _jolt(b: Button, force: float) -> void:
	b.pivot_offset = Vector2(0, b.size.y / 2)
	var a := 0.03 + 0.05 * force
	var t := b.create_tween()
	t.tween_property(b, "rotation", a, 0.04)
	t.tween_property(b, "rotation", -a * 0.7, 0.05)
	t.tween_property(b, "rotation", a * 0.3, 0.05)
	t.tween_property(b, "rotation", 0.0, 0.06)


## Rebond d'échelle à la régénération.
static func _pop(b: Button) -> void:
	b.pivot_offset = Vector2(0, b.size.y / 2)
	var t := b.create_tween()
	t.tween_property(b, "scale", Vector2.ONE * 1.1, 0.12)
	t.tween_property(b, "scale", Vector2.ONE, 0.15)


## Coup k : quelques éclats au point frappé, de plus en plus nombreux.
static func _chips(b: Button, menu: PauseMenu, k: int) -> void:
	var at := b.get_global_mouse_position()
	if not b.get_global_rect().has_point(at):
		at = b.get_global_rect().get_center()
	menu.cursor.burst(at, b.get_theme_color("font_color"), 2 + k * 2, 60.0 + 12.0 * k)


## Dernier coup : tout le texte vole en éclats.
static func _shatter(b: Button, menu: PauseMenu) -> void:
	var r := b.get_global_rect()
	menu.cursor.shatter(r, b.get_theme_color("font_color"), clampi(roundi(r.size.x * SHARDS), 40, 110))
