class_name LaserBeam
extends Node3D
## Faisceau des lasers : il va d'un mur latéral à l'autre (le long de x) et file le long de z. Bas (à sauter), haut (à
## passer accroupi ou en glissade), ou rideau vertical percé d'une brèche (se décaler). Porté par deux émetteurs qui
## glissent sur les rails des murs ; il se charge (CHARGE) au mur de départ avant de partir, en bourdonnant. Qui touche
## le joueur (spend) pâlit et le traverse, sans plus jamais toucher : l'erreur se voit.
## Coordonnées de l'étage (sol à y = 0).

enum Kind { LOW, HIGH, CURTAIN }

const LOW_Y := 0.35  # bas : on saute par-dessus
const HIGH_Y := 1.35  # haut : entre la tête accroupie (1,1 m) et la tête debout (1,8 m)
const CURTAIN_H := 2.6
const BREACH := 1.8  # largeur de la brèche d'un rideau (m)
const THICK := 0.12  # épaisseur touchante
const CHARGE := 0.6  # l'émetteur se charge avant de lâcher le faisceau (s)
const RED := Color(1.0, 0.12, 0.08)
const SPENT := 0.25  # éclat d'un faisceau qui a touché
const FADE := 0.25  # il pâlit en tant de s
const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.12, 0.08);
uniform float strength = 1.0;
instance uniform float fade = 1.0;
void fragment() {
	float edge = abs(dot(NORMAL, VIEW));
	ALBEDO = tint * strength * fade * pow(edge, 3.0);
}
"""

static var _mats := {}  # force -> matériau

var kind := Kind.LOW
var z := 0.0
var dir := 1.0  # sens de la course le long de z
var speed := 4.0
var breach := 0.0  # centre de la brèche d'un rideau (x)
var charging := CHARGE
var spent := false  ## il a touché le joueur : pâli, il passe au travers
var fade := 1.0  ## éclat, de 1 à SPENT (spend)
var _half := 10.0
var _w: MineFloor
var _hum: AudioStreamPlayer3D
var _rays: Array[Node3D] = []
var _emitters: Array[Node3D] = []
var _bars: Array[MeshInstance3D] = []


static func glow(strength: float) -> ShaderMaterial:
	if not _mats.has(strength):
		var sh := Shader.new()
		sh.code = SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("strength", strength)
		_mats[strength] = m
	return _mats[strength]


func setup(w: MineFloor, k: Kind, half: float, from_dir: float, v: float, rng: RandomNumberGenerator) -> void:
	_w = w
	kind = k
	_half = half
	dir = from_dir
	speed = v
	z = -dir * (half - 0.6)  # part du mur d'en face
	breach = rng.randf_range(-half + 4.0, half - 4.0)  # en groupe, la même pour tous (TrialShare)
	var steel := w.material(Color(0.2, 0.21, 0.24))
	for s in [-1.0, 1.0]:
		var e := Node3D.new()
		add_child(e)
		w.box(e, Vector3(0.3, 0.32 if k != Kind.CURTAIN else CURTAIN_H, 0.4), Vector3.ZERO, steel)
		var lens := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.09
		cyl.bottom_radius = 0.09
		cyl.height = 0.06
		lens.mesh = cyl
		lens.material_override = w.material(RED, true)
		lens.rotation.z = PI / 2.0
		lens.position.x = -s * 0.17
		e.add_child(lens)
		e.position.x = s * (half - 0.2)
		_emitters.append(e)
	match k:
		Kind.CURTAIN:
			_ray(Vector2(-half, breach - BREACH / 2.0), CURTAIN_H)
			_ray(Vector2(breach + BREACH / 2.0, half), CURTAIN_H)
		_:
			_ray(Vector2(-half, half), 0.0)
	_place()
	for r in _rays:
		r.visible = false
	_hum = w.sfx.loop("synth_laser_hum", global_position, -14.0)
	w.sfx.at("synth_laser_charge", to_global(Vector3(-half + 0.5, _y(), 0.0)), -6.0)
	w.sfx.at("synth_laser_charge", to_global(Vector3(half - 0.5, _y(), 0.0)), -6.0)


func _y() -> float:
	return LOW_Y if kind == Kind.LOW else HIGH_Y if kind == Kind.HIGH else CURTAIN_H / 2.0


## Un pan de faisceau de x0 à x1 ; tall : rideau vertical de cette hauteur, 0 : simple trait.
func _ray(span: Vector2, tall: float) -> void:
	var length := span.y - span.x
	if length <= 0.05:
		return
	var holder := Node3D.new()
	holder.position.x = (span.x + span.y) / 2.0
	add_child(holder)
	if tall > 0.0:
		for i in 6:  # rideau : six traits l'un au-dessus de l'autre
			_bar(holder, length, (i + 0.5) * tall / 6.0 - tall / 2.0)
	else:
		_bar(holder, length, 0.0)
	_rays.append(holder)


func _bar(parent: Node3D, length: float, y: float) -> void:
	for layer in [[0.025, 6.0], [0.11, 1.2]]:  # cœur vif, halo
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = layer[0]
		cyl.bottom_radius = layer[0]
		cyl.height = length
		cyl.radial_segments = 8
		cyl.rings = 1
		mi.mesh = cyl
		mi.material_override = glow(layer[1])
		mi.rotation.z = PI / 2.0
		mi.position.y = y
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		_bars.append(mi)


func _place() -> void:
	position = Vector3(0.0, _y(), z)


## Avance ; faux une fois sorti de la salle.
func step(delta: float) -> bool:
	if charging > 0.0:
		charging -= delta
		var on := fmod(charging, 0.16) < 0.08  # les émetteurs clignotent
		for e in _emitters:
			e.scale = Vector3.ONE * (1.15 if on else 1.0)
		if charging <= 0.0:
			for r in _rays:
				r.visible = true
		return true
	z += dir * speed * delta
	_place()
	if is_instance_valid(_hum):
		_hum.global_position = global_position
	return absf(z) < _half - 0.3


## Il a touché le joueur : il pâlit (FADE s, jusqu'à SPENT) et continue sa course à travers lui.
func spend() -> void:
	spent = true
	create_tween().tween_method(_dim, 1.0, SPENT, FADE)


func _dim(k: float) -> void:
	fade = k
	for mi in _bars:
		mi.set_instance_shader_parameter("fade", k)


## Le joueur (pieds feet, tête top, position p dans l'étage, rayon radius) est-il touché ? Jamais par un faisceau qui
## a déjà touché.
func hits(p: Vector3, feet: float, top: float, radius: float) -> bool:
	if spent or charging > 0.0 or absf(p.z - z) > radius + THICK / 2.0:
		return false
	match kind:
		Kind.LOW:
			return feet < LOW_Y + THICK / 2.0
		Kind.HIGH:
			return top > HIGH_Y - THICK / 2.0
	return absf(p.x - breach) > BREACH / 2.0 - radius


## Distance (m) avant d'atteindre le joueur à z = pz, négative s'il est déjà passé.
func ahead(pz: float) -> float:
	return (pz - z) * dir


func _exit_tree() -> void:
	if _w:
		_w.sfx.stop_loop(_hum)
