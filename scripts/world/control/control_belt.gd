class_name ControlBelt
extends Node3D
## Ce qui bouge sur le convoyeur géant de la salle de monitoring. À chaque cycle : la machine imprime une rangée de
## blocs de pépites (d'abord un hologramme, puis chaque tête, au bout de son rayon, fait monter le bloc de la bande),
## pendant que la rangée arrivée à la trappe se défait en hologramme et se reforme à sa place sur la pile
## (ControlPile.place) ; puis la bande avance d'un cran. Pile complète : tout s'arrête, voyants au vert, têtes en veille.
## Les rangées sont toutes pareilles : au bout d'un cran, tout revient d'un cran en arrière sans que cela se voie.
## Étage de boss : convoyeur vide. À côté, un projecteur fait tourner l'hologramme de ce qui se fabrique.

const TOP := 1.0  # dessus de la bande (m)
const RAIL := 4.4  # poutre des têtes
const PITCH := 1.15  # écart entre deux rangées
const HEAD_LANES := 4  # blocs par tête, au plus
const BEAT := 0.36  # un bloc par tête (s)
const STEP := 0.7  # la bande avance d'un cran (s)
const REST := 0.25  # entre l'impression et le pas (s)
const NUBS := 9  # pépites par bloc

var kit: ControlKit
var pile: ControlPile
var n := 0
var ready_to_drop := false  # pile complète
var _t := 0.0
var _beat := 0  # tours de têtes faits dans ce cycle
var _slots := 0
var _moving := false
var _order: Array[int] = []  # rangs des blocs d'une rangée, dans l'ordre où les têtes les font
var _cargo := Node3D.new()  # tout ce qui avance
var _tread: MultiMeshInstance3D
var _lots := []  # [blocs, pépites] : rangée de tête, rangées du milieu, rangée en cours
var _heads: Array[Node3D] = []
var _beams: Array[MeshInstance3D] = []
var _plan: MultiMeshInstance3D  # la rangée en cours, en hologramme
var _flash: MultiMeshInstance3D  # blocs qui se défont et se reforment
var _flash_mat: ShaderMaterial
var _model := Node3D.new()  # hologramme du projecteur
var _lamps: Array[MeshInstance3D] = []
var _lamp: OmniLight3D
var _fresh_x := 0.0


## Axe de la machine pour une bande qui part de x0 : un nombre entier de crans.
static func machine_x(x0: float) -> float:
	return x0 + 0.6 + maxi(3, roundi((12.6 - x0 - 0.6) / PITCH)) * PITCH


func setup(k: ControlKit, f: int, p: ControlPile, x0: float, lane: float, boss: bool) -> void:
	kit = k
	pile = p
	var x1 := machine_x(x0)
	_fresh_x = x1
	add_child(_cargo)
	_treads(x0, x1 + 1.4, lane)
	_projection(lane, boss)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(x1 - 0.8, TOP + 1.6, 0)
	_lamp.omni_range = lane + 5.0
	_lamp.light_color = ControlKit.HOLO
	_lamp.light_cull_mask = MineFloor.DARK
	_lamp.light_volumetric_fog_energy = 0.0
	add_child(_lamp)
	for s in [-1.0, 1.0]:  # voyants de la barrière
		_lamps.append(ControlBatch.part(self, Vector3(0.2, 0.2, 0.2), Vector3(x0 - 0.05, 1.6, s * (lane + 0.3)), null))
	_light(boss)
	if boss:
		return
	n = Economy.grid_size(f)
	var heads := ceili(n / float(HEAD_LANES))
	_slots = ceili(n / float(heads))
	for i in _slots:
		for h in heads:
			if h * _slots + i < n:
				_order.append(h * _slots + i)
	_rows(f, x0 + 0.6)
	var glow := kit.w.material(ControlKit.HOLO, true, true)
	var iron := kit.w.surface("iron", Color(0.3, 0.3, 0.32), false, true)
	for h in heads:
		var head := Node3D.new()
		head.position = Vector3(x1, RAIL, _lane(h * _slots))
		add_child(head)
		ControlBatch.part(head, Vector3(0.6, 0.3, 0.5), Vector3(0, -0.15, 0), iron)
		ControlBatch.part(head, Vector3(0.24, 0.35, 0.24), Vector3(0, -0.45, 0), iron)
		ControlBatch.part(head, Vector3(0.12, 0.1, 0.12), Vector3(0, -0.67, 0), glow)
		var drop := RAIL - 0.7 - TOP
		_beams.append(ControlBatch.part(head, Vector3(0.14, drop, 0.14), Vector3(0, -0.7 - drop / 2, 0), kit.beam))
		_heads.append(head)
	_print(0.0)


func _lane(i: int) -> float:
	return (i - (n - 1) / 2.0) * ControlPile.SCALE


## Lattes de la bande, qui avancent avec elle.
func _treads(x0: float, x1: float, lane: float) -> void:
	var gap := PITCH / 2.0
	var count := int((x1 - x0) / gap) - 1
	var mm := ControlBatch.multimesh(Shapes.box(Vector3(0.09, 0.03, lane * 2 - 0.1)), count)
	for k in count:
		mm.set_instance_transform(k, Transform3D(Basis(), Vector3(x0 + (k + 1.5) * gap, TOP + 0.01, 0)))
	_tread = ControlBatch.instance(mm, kit.w.material(Color(0.17, 0.17, 0.19), false, true))
	add_child(_tread)


## Trois lots de blocs, faits de la même rangée : celle de tête, qui se défait ; celles du milieu ; celle en cours.
func _rows(f: int, front: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(f) + 1
	var tones: Array[Color] = []
	var nubs: Array[Transform3D] = []
	var tints: Array[Color] = []
	for j in n:
		var m := Economy.roll_material(f, rng)
		var tone := ArtStyle.rock_shade(m)
		tones.append(Color(tone, tone, tone))
		for q in NUBS:
			nubs.append(ControlPile.nub(Vector3.ZERO, [0, 1, 3, 4, 5][q % 5], rng))
			tints.append(Economy.color(m))
	var rows := roundi((_fresh_x - front) / PITCH)
	for lot in [[0], range(1, rows), [rows]]:
		var blocks := ControlBatch.multimesh(kit.w.cube(1.0), lot.size() * n, true)
		var bits := ControlBatch.multimesh(kit.w.cube(MineFloor.NUB), lot.size() * n * NUBS, true)
		for r in lot.size():
			for j in n:
				var at := _block(front + lot[r] * PITCH, _order[j])
				var i: int = r * n + j
				blocks.set_instance_transform(i, at)
				blocks.set_instance_color(i, tones[_order[j]])
				for q in NUBS:
					bits.set_instance_transform(i * NUBS + q, at * nubs[_order[j] * NUBS + q])
					bits.set_instance_color(i * NUBS + q, tints[_order[j] * NUBS + q])
		_cargo.add_child(ControlBatch.instance(blocks, kit.rock))
		_cargo.add_child(ControlBatch.instance(bits, kit.nub_mat))
		_lots.append([blocks, bits])
	var plan := ControlBatch.multimesh(Shapes.box(Vector3.ONE * 1.03), n)
	for j in n:
		plan.set_instance_transform(j, _block(_fresh_x, j))
	_plan = ControlBatch.instance(plan, kit.print_holo)
	add_child(_plan)
	_flash_mat = ControlShaders.holo(ControlKit.HOLO, 0.0, 4.0)
	_flash = ControlBatch.instance(ControlBatch.multimesh(Shapes.box(Vector3.ONE), _heads_count() * 2), _flash_mat)
	_flash.multimesh.visible_instance_count = 0
	add_child(_flash)


func _heads_count() -> int:
	return ceili(n / float(HEAD_LANES))


## Bloc posé sur la bande, en x, au rang lane ; grown : part déjà imprimée, de bas en haut.
func _block(x: float, lane: int, grown := 1.0) -> Transform3D:
	var s := ControlPile.SCALE
	return Transform3D(Basis.from_scale(Vector3(s, s * grown, s)), Vector3(x, TOP + s * grown / 2, _lane(lane)))


## Hologramme du projecteur : un bloc qui tourne, ses pépites ; celui du boss, plus gros et rouge.
func _projection(lane: float, boss: bool) -> void:
	var tint := ControlKit.ALERT if boss else ControlKit.HOLO
	var p := Vector3(ControlRoom.PROJECTOR_X, 0, ControlRoom.projector_z(lane))
	var cone := CylinderMesh.new()  # faisceau à quatre pans
	cone.radial_segments = 4
	cone.rings = 1
	cone.top_radius = 1.0
	cone.bottom_radius = 0.35
	cone.height = 1.2
	cone.cap_top = false
	cone.cap_bottom = false
	var ray := MeshInstance3D.new()
	ray.mesh = cone
	ray.material_override = ControlShaders.beam(tint, 0.3)
	ray.position = p + Vector3.UP * 0.98
	ray.layers = MineFloor.DARK
	add_child(ray)
	_model.position = p + Vector3.UP * 2.8
	add_child(_model)
	var side := 2.1 if boss else 1.7
	ControlBatch.part(_model, Vector3.ONE * side, Vector3.ZERO, ControlShaders.holo(tint, 0.8))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var bits := ControlBatch.multimesh(Shapes.box(Vector3.ONE * 0.24), 14)
	for k in bits.instance_count:
		var t := ControlPile.nub(Vector3.ZERO, k % 6, rng)
		bits.set_instance_transform(k, Transform3D(Basis(), t.origin * side))
	_model.add_child(ControlBatch.instance(bits, ControlShaders.holo(tint, 1.0, 2.0)))


func _light(boss: bool) -> void:
	var c := ControlKit.ALERT if boss else (Color(0.25, 1.0, 0.4) if ready_to_drop else Color(1.0, 0.55, 0.1))
	for l in _lamps:
		l.material_override = kit.w.material(c, true, true)


## Une image d'animation, tant que la salle est en vue (ControlRoom).
func tick(delta: float) -> void:
	_model.rotation.y += delta * 0.9
	_model.position.y += sin(Time.get_ticks_msec() * 0.0016) * delta * 0.06
	_lamp.light_energy = 0.9 + 0.5 * sin(Time.get_ticks_msec() * 0.021) * float(not ready_to_drop and n > 0 and not _moving)
	if n == 0:
		return
	_flash_mat.set_shader_parameter("strength", maxf(1.0 - (_t - _beat * BEAT) / BEAT, 0.0) if not _moving and _beat > 0 else 0.0)
	if ready_to_drop:
		_flash_mat.set_shader_parameter("strength", 0.0)
		for h in _heads.size():  # en veille : les têtes balancent à peine
			_heads[h].position.z = _lane(h * _slots) + 0.12 * sin(Time.get_ticks_msec() * 0.0011 + h)
		return
	_t += delta
	if _moving:
		var k := minf(_t / STEP, 1.0)
		_advance(smoothstep(0.0, 1.0, k))
		if k >= 1.0:
			_advance(0.0)
			_moving = false
			_t = 0.0
			_beat = 0
			_print(0.0)
		return
	_print(_t / BEAT)
	if _t < _slots * BEAT + REST:
		return
	if pile.left == 0:  # tout est livré : la rangée suivante attend sur la bande
		ready_to_drop = true
		for b in _beams:
			b.visible = false
		_light(false)
		return
	_moving = true
	_t = 0.0
	_plan.visible = false
	kit.w.sfx.at("synth_belt", to_global(Vector3(_fresh_x - 3.0, TOP, -3.0)), -10.0, 0.06)


func _advance(k: float) -> void:
	_cargo.position.x = -k * PITCH
	_tread.position.x = -fmod(k * PITCH, PITCH / 2.0)


## Rangée en cours à step tours de têtes : blocs finis, ceux qui montent sous leur rayon ; à chaque tour fini, autant de
## blocs quittent la rangée de tête pour la pile.
func _print(step: float) -> void:
	var done := mini(int(step), _slots)
	var heads := _heads_count()
	while _beat < done:
		_beat += 1
		_deliver((_beat - 1) * heads)
	var finished := mini(done * heads, n)
	var fresh: MultiMesh = _lots[2][0]
	var grown := clampf(step - done, 0.02, 1.0)
	for j in range(maxi(finished - heads, 0), mini(finished + heads, n)):
		fresh.set_instance_transform(j, _block(_fresh_x, _order[j], 1.0 if j < finished else grown))
	fresh.visible_instance_count = mini(finished + heads, n) if done < _slots else n
	_lots[2][1].visible_instance_count = finished * NUBS
	_plan.visible = true
	for h in _heads.size():
		var at := mini(done, _slots - 1)
		var busy: bool = done < _slots and h * _slots + at < n
		var from := _lane(h * _slots + maxi(at - 1, 0))
		var to := _lane(mini(h * _slots + at, n - 1))
		_heads[h].position.z = lerpf(from, to, smoothstep(0.0, 0.25, step - at)) if at > 0 else to
		_beams[h].visible = busy
	if done == 0:
		_lots[0][0].visible_instance_count = n
		_lots[0][1].visible_instance_count = n * NUBS


## Blocs de la rangée de tête livrés à la pile, à partir du rang de fabrication first.
func _deliver(first: int) -> void:
	var count := mini(_heads_count(), n - first)
	var spots := pile.place(count)
	var mm := _flash.multimesh
	var shown := 0
	for k in spots.size():  # les derniers rangs partent les premiers : visible_instance_count les retire
		var j := n - 1 - first - k
		for t in [_block(_fresh_x - _rows_span(), _order[j]), Transform3D(Basis.from_scale(Vector3.ONE * ControlPile.SCALE), spots[k])]:
			mm.set_instance_transform(shown, t.scaled_local(Vector3.ONE * 1.08))
			shown += 1
	mm.visible_instance_count = shown
	var rest: int = n - first - spots.size() if not spots.is_empty() else _lots[0][0].visible_instance_count
	_lots[0][0].visible_instance_count = rest
	_lots[0][1].visible_instance_count = rest * NUBS


func _rows_span() -> float:
	return PITCH * ((_lots[1][0] as MultiMesh).instance_count / float(n) + 1.0)
