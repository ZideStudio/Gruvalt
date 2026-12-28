class_name GasValve
extends StaticBody3D
## Vanne de la fuite de gaz : un tuyau qui sort du mur (ou du sol), un volant rouge, un jet de gaz (particules
## légères, vues de près dans la brume), une nappe de gaz qui s'amasse autour d'elle, et son sifflement en boucle. On la
## ferme en la tenant (grab, comme le levier : action principale ou E maintenus) et en décrivant des cercles avec la vue
## autour du volant, dans son sens (turn : horaire ou antihoraire, tiré au hasard), sans jamais lâcher : le volant suit
## le regard, on la visse ; à l'envers, on la dévisse. Fermée au bout de close radians. Au survol, deux flèches courbes
## (en haut, en bas) montrent le sens : elles s'effacent quand on tourne bien, clignotent à l'envers. reopen : elle se
## rouvre une fois, un peu plus tard. Lâchée avant d'être fermée, elle se dévisse peu à peu (unwind) : on la ferme d'une
## traite. Origine au pied du tuyau ; le volant regarde +z.

signal closed

const PIPE := 0.5  # longueur du tuyau jusqu'au volant (m)
const WHEEL := 0.28  # rayon du volant
const REACH := 3.0  # au-delà, le volant ne tourne plus
const SQUEAK := 0.42  # grincement, toutes les… (s)
const RED := Color(0.85, 0.12, 0.08)
const ARROW := Color(1.0, 0.85, 0.3)
const ARC := 1.1  # étendue de chaque flèche (rad)
const CORE := 0.04  # regard trop près du centre : l'angle n'y veut rien dire (m)
const SEEN := 0.3  # le sens du dernier mouvement compte encore… (s)
const BLINK := 0.12
const PUFF := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.55, 0.7, 0.18);
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = tint * COLOR.a * smoothstep(1.0, 0.0, d) * 0.6;
}
"""

static var _puff_mat: ShaderMaterial

var w: MineFloor
var close := 3.5  # vue à tourner pour la fermer (rad)
var unwind := 0.0  # lâchée, elle se dévisse de tant (rad/s)
var turn := 1.0  # sens : 1 horaire (vu de face), -1 antihoraire
var progress := 0.0  # 0 : ouverte, 1 : fermée
var shut := false
var reopen := false  # se rouvrira une fois
var held := false
var _wheel := Node3D.new()
var _jet := CPUParticles3D.new()
var _hiss: AudioStreamPlayer3D
var _rim: Array[MeshInstance3D] = []
var _squeak := 0.0
var _hovered := false
var _angle := NAN  # angle du regard autour du volant à l'image d'avant (NAN : aucun)
var _arrows := Node3D.new()  # les deux flèches courbes du sens
var _moved := 0.0  # temps restant où le dernier mouvement compte (SEEN)
var _wrong := false  # ce dernier mouvement était à l'envers
var _blink := 0.0


func build(world: MineFloor, rng: RandomNumberGenerator) -> void:
	w = world
	var steel := w.material(Color(0.32, 0.34, 0.37))
	var pipe := MeshInstance3D.new()
	pipe.mesh = Shapes.box(Vector3(0.16, 0.16, PIPE))
	pipe.material_override = steel
	pipe.position.z = PIPE / 2.0
	add_child(pipe)
	_wheel.position.z = PIPE + 0.04
	add_child(_wheel)
	var torus := TorusMesh.new()
	torus.inner_radius = WHEEL - 0.04
	torus.outer_radius = WHEEL + 0.03
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = w.material(RED)
	ring.rotation.x = PI / 2.0
	_wheel.add_child(ring)
	_rim.append(ring)
	for k in 3:
		var spoke := MeshInstance3D.new()
		spoke.mesh = Shapes.box(Vector3(WHEEL * 2.0, 0.05, 0.05))
		spoke.material_override = w.material(RED)
		spoke.rotation.z = k * PI / 3.0
		_wheel.add_child(spoke)
		_rim.append(spoke)
	var col := CollisionShape3D.new()  # à saisir : le volant et le bout du tuyau
	var box := BoxShape3D.new()
	box.size = Vector3(WHEEL * 2.2, WHEEL * 2.2, 0.3)
	col.shape = box
	col.position.z = PIPE
	add_child(col)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	quad.material = puff_material()
	_jet.mesh = quad
	_jet.amount = 24
	_jet.lifetime = 1.3
	_jet.direction = Vector3(0.0, 0.25, 1.0)
	_jet.spread = 18.0
	_jet.initial_velocity_min = 1.2
	_jet.initial_velocity_max = 2.0
	_jet.gravity = Vector3(0.0, 0.15, 0.0)
	_jet.scale_amount_min = 0.6
	_jet.scale_amount_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	_jet.color_ramp = fade
	_jet.position = Vector3(0.12, 0.0, PIPE - 0.1)  # la fuite, au joint du volant
	add_child(_jet)
	_hiss = w.sfx.loop("synth_hiss", _jet.global_position, -7.0)
	var cloud := CPUParticles3D.new()  # la nappe qui s'amasse autour de la vanne, lente et large
	var big := QuadMesh.new()
	big.size = Vector2(1.8, 1.8)
	big.material = _puff_mat
	cloud.mesh = big
	cloud.amount = 10
	cloud.lifetime = 6.0
	cloud.preprocess = 0.0
	cloud.direction = Vector3(0.0, 0.1, 1.0)
	cloud.spread = 70.0
	cloud.initial_velocity_min = 0.15
	cloud.initial_velocity_max = 0.45
	cloud.gravity = Vector3.ZERO
	cloud.scale_amount_min = 0.8
	cloud.scale_amount_max = 2.2
	var swell := Gradient.new()
	swell.set_color(0, Color(1, 1, 1, 0.0))
	swell.add_point(0.3, Color(1, 1, 1, 0.35))
	swell.set_color(swell.get_point_count() - 1, Color(1, 1, 1, 0.0))
	cloud.color_ramp = swell
	cloud.position = _jet.position
	add_child(cloud)
	turn = 1.0 if rng.randf() < 0.5 else -1.0  # le même sens chez tous (épreuve commune)
	_arrows.position = _wheel.position + Vector3.BACK * 0.07
	_arrows.visible = false
	add_child(_arrows)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = ARROW
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mid in [PI / 2.0, -PI / 2.0]:  # en haut, en bas
		var mi := MeshInstance3D.new()
		mi.mesh = _arc(mid, WHEEL + 0.13)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arrows.add_child(mi)


## Flèche courbe autour du volant, centrée sur l'angle mid, au rayon r, pointée dans le sens turn : un ruban, puis sa
## pointe.
func _arc(mid: float, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var go := -turn  # horaire, vu de face : l'angle baisse
	var a0 := mid - go * ARC / 2.0
	var a1 := mid + go * ARC / 2.0 - go * 0.22  # le ruban s'arrête où la pointe commence
	var half := 0.025
	var n := 12
	for i in n:
		var u := lerpf(a0, a1, float(i) / n)
		var v := lerpf(a0, a1, float(i + 1) / n)
		var p := [_at(u, r - half), _at(u, r + half), _at(v, r + half), _at(v, r - half)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(p[k])
	for k in [_at(a1, r - half * 3.2), _at(a1, r + half * 3.2), _at(mid + go * ARC / 2.0, r)]:
		st.add_vertex(k)
	return st.commit()


static func _at(a: float, r: float) -> Vector3:
	return Vector3(cos(a), sin(a), 0.0) * r


## Matériau des bouffées de gaz (jet, nappe, aspiration de la fin).
static func puff_material() -> ShaderMaterial:
	if _puff_mat == null:
		var sh := Shader.new()
		sh.code = PUFF
		_puff_mat = ShaderMaterial.new()
		_puff_mat.shader = sh
	return _puff_mat


func grab() -> void:
	held = true
	_angle = NAN


func release() -> void:
	held = false


func hint() -> String:
	return tr("HINT_VALVE_SHUT") if shut else tr("HINT_VALVE_CW" if turn > 0.0 else "HINT_VALVE_CCW")


func usable() -> bool:
	return not shut


func _process(delta: float) -> void:
	var hovered := not shut and (held or w.player.target == self)
	if hovered != _hovered:
		_hovered = hovered
		for mi in _rim:
			mi.material_overlay = CelShading.hover() if hovered else null
	_moved = maxf(_moved - delta, 0.0)
	_blink += delta
	_arrows.visible = hovered and (_moved <= 0.0 or (_wrong and fmod(_blink, BLINK * 2.0) < BLINK))
	if shut:
		return
	if not held:
		_unwind(delta)
		return
	var spun := _spin() * turn  # horaire : l'angle du regard baisse
	if is_nan(spun) or is_zero_approx(spun) or w.player.global_position.distance_to(global_position) > REACH:
		return
	_moved = SEEN
	_wrong = spun < 0.0
	progress = clampf(progress + spun / close, 0.0, 1.0)
	_wheel.rotation.z = -progress * close * turn  # le volant suit le regard
	_squeak -= absf(spun) * 3.0
	if _squeak <= 0.0:
		_squeak = SQUEAK
		w.sfx.at("synth_valve", _wheel.global_position, -8.0, 0.1)
	if progress >= 1.0:
		_shut(true)


## Lâchée à moitié fermée : le volant revient de lui-même, en grinçant.
func _unwind(delta: float) -> void:
	if progress <= 0.0 or unwind <= 0.0:
		return
	progress = maxf(progress - unwind / close * delta, 0.0)
	_wheel.rotation.z = -progress * close * turn
	_squeak -= unwind * delta * 3.0
	if _squeak <= 0.0:
		_squeak = SQUEAK
		w.sfx.at("synth_valve", _wheel.global_position, -12.0, 0.1)


## Rotation du regard autour du volant depuis l'image d'avant (rad, sens horaire vu de face : négatif), NAN si le
## regard ne croise pas son plan ou passe trop près du centre.
func _spin() -> float:
	var cam := w.player.cam
	var dir := -cam.global_basis.z
	var n := _wheel.global_basis.z
	var along := dir.dot(n)
	if absf(along) < 0.05:
		_angle = NAN
		return NAN
	var hit := cam.global_position + dir * (_wheel.global_position - cam.global_position).dot(n) / along
	var local := _wheel.global_transform.affine_inverse() * hit
	local = local.rotated(Vector3.BACK, _wheel.rotation.z)  # le volant tourne avec : l'angle se lit dans son support
	if Vector2(local.x, local.y).length() < CORE:
		_angle = NAN
		return NAN
	var a := atan2(local.y, local.x)
	var d := NAN if is_nan(_angle) else wrapf(a - _angle, -PI, PI)
	_angle = a
	return -d


## Fermée (on) : plus de jet ni de sifflement ; rouverte : tout repart, le volant revient en arrière.
func _shut(on: bool) -> void:
	shut = on
	_jet.emitting = not on
	if on:
		w.sfx.stop_loop(_hiss)
		_hiss = null
		w.sfx.at("click", _wheel.global_position, -6.0)
		closed.emit()
	else:
		progress = 0.0
		create_tween().tween_property(_wheel, "rotation:z", 0.0, 0.5)
		_hiss = w.sfx.loop("synth_hiss", _jet.global_position, -7.0)


## Plus de jet ni de sifflement (fin de l'épreuve : la vanne attend le noir pour disparaître).
func hush() -> void:
	_jet.emitting = false
	_arrows.visible = false
	set_process(false)
	for mi in _rim:
		mi.material_overlay = null
	w.sfx.stop_loop(_hiss)
	_hiss = null


## Se rouvre (gaz qui repart) : une seule fois.
func burst() -> void:
	reopen = false
	_shut(false)


func _exit_tree() -> void:
	if w:
		w.sfx.stop_loop(_hiss)
