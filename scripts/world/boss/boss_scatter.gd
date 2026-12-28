class_name BossScatter
extends Node3D
## Les blocs rouges d'un boss à frénésie (BossTrial), quand ses quatre faces sont débarrassées : le bloc tourbillonne
## (BossSpin) et en projette des petits dans toute la salle, à pépites noires. Le premier tombe près du joueur, rougit,
## porte le repère (jusqu'au premier coup) et se casse en quelques coups (balance.json : boss_block_hits) ; une traînée
## rouge (BossTrail) l'y désigne depuis le bloc du boss. De chaque bloc cassé, une traînée file vers le plus proche de
## ceux qui restent, qui rougit à son arrivée, sans repère, et ainsi de suite. Nœud de l'étage, en coordonnées de l'étage.

signal cleared  ## tous les blocs cassés

const SPIN_TIME := 3.4  # durée du tourbillon (s)
const TURNS := 4  # tours complets : les faces reviennent à leur place
const FIRST_THROW := 1.1  # premier bloc lancé ; le dernier atterrit à la fin du tourbillon (s)
const FLIGHT := 0.8  # vol d'un bloc (s)
const ARC := 3.0  # hauteur de sa cloche (m)
const NEAR := Vector2(3.0, 5.0)  # distance du premier bloc au joueur (m)
const CLEAR := 1.5  # écart des blocs à la demi-diagonale du bloc du boss (m)
const WALL := 2.5  # marge aux murs et au mobilier qui les longe (m)
const LANDING := 4.0  # ni devant la porte palière (m)
const GAP := 3.0  # écart entre deux blocs (m)
const NUBS := 10  # pépites d'un bloc
const REST := 0.7  # du dernier bloc cassé à la suite (s)
const GONE := 1.5  # après un effondrement général, le nœud disparaît (s)

var trial: BossTrial
var w: MineFloor
var hot := false  ## un bloc a rougi et il en reste : le décompte tourne
var _blocks := []  # {body, nubs, down, lit, broken}
var _mat := StandardMaterial3D.new()  # pépites rouges, qui clignotent ensemble
var _spin: BossSpin
var _turning := true
var _over := false
var _tweens: Array[Tween] = []
var _t := 0.0


static func run(boss: BossTrial) -> BossScatter:
	var s := BossScatter.new()
	s.trial = boss
	s.w = boss.w
	boss.w.level.add_child(s)
	return s


func _ready() -> void:
	_mat.emission_enabled = true
	CelShading.toon(_mat)
	_blink()
	var block := trial.block
	block.body.collision_layer = 0
	_spin = BossSpin.run(trial, SPIN_TIME * 0.6, false)
	var turn := _tween()
	turn.tween_property(block, "rotation:y", TAU * TURNS, SPIN_TIME).from(0.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turn.tween_callback(_stopped)
	var spots := _spots(int(trial.spec.blocks))
	var every := (SPIN_TIME - FIRST_THROW - FLIGHT) / maxf(spots.size() - 1, 1.0)
	for i in spots.size():
		_blocks.append(_block(spots[i]))
		var t := _tween()
		t.tween_interval(FIRST_THROW + every * i)
		t.tween_callback(_throw.bind(i))


## Blocs encore à casser.
func left() -> int:
	return _blocks.filter(func(b): return not b.broken).size()


## Temps écoulé ou console : tout s'effondre.
func clear() -> void:
	if _over:
		return
	_over = true
	hot = false
	for t in _tweens:
		t.kill()
	_spin.stop()
	if is_instance_valid(trial.block):
		trial.block.rotation.y = 0.0
	w.hud.cue.point(Callable())
	var bodies := _blocks.filter(func(b): return not b.broken).map(func(b): return b.body)
	BlockDamage.crumble(w, bodies.filter(func(b): return b.visible), 0.3)
	get_tree().create_timer(GONE, false).timeout.connect(queue_free)


func _tween() -> Tween:
	var t := create_tween()
	_tweens.append(t)
	return t


## Bloc posé à sa place, caché et traversable tant qu'il n'est pas lancé : roche sombre, pépites noires ; les coups n'y
## font rien tant qu'il n'a pas rougi.
func _block(at: Vector3) -> Dictionary:
	var body := TrialBlocks.make(w, self, at, 0, Callable(), "stone", false, true)
	var vis := body.get_child(0)
	vis.get_meta("rock").set_instance_shader_parameter("tone", BossBlock.TONE)
	body.set_meta("shade", BossBlock.TONE)
	body.set_meta("on_hit", _thud)
	body.collision_layer = 0
	body.visible = false
	var nubs: MultiMeshInstance3D = vis.get_children().filter(func(c): return c is MultiMeshInstance3D)[0]
	nubs.material_override = w.material(BossNubs.BLACK)
	return {"body": body, "nubs": nubs, "down": false, "lit": false, "broken": false}


## Places des n blocs : le premier près du joueur, les autres un par secteur autour du bloc du boss, à partir du sien.
func _spots(n: int) -> Array:
	var me := w.level.to_local(w.player.global_position)
	me.y = 0.0
	var inner := trial.block.size * 0.71 + CLEAR
	var out := []
	for t in 80:
		var p := me + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(NEAR.x, NEAR.y)
		if _ok(p, out, me, inner):
			out.append(p)
			break
	if out.is_empty():  # joueur collé à un coin : droit devant lui, du côté du large
		out.append((me if me.length() > 1.0 else Vector3.BACK).normalized() * (inner + 1.0))
	var a0 := atan2(out[0].z, out[0].x)
	for i in range(1, n):
		var p := Vector3.ZERO
		for t in 40:
			var a := a0 + TAU * (i + randf_range(-0.35, 0.35)) / n
			var dir := Vector3(cos(a), 0.0, sin(a))
			var reach := (MineFloor.ROOM_HALF - WALL) / maxf(absf(dir.x), absf(dir.z))
			p = dir * randf_range(minf(inner, reach), reach)
			if _ok(p, out, me, inner):
				break
		out.append(p)
	return out


func _ok(p: Vector3, taken: Array, me: Vector3, inner: float) -> bool:
	var room := MineFloor.ROOM_HALF
	if maxf(absf(p.x), absf(p.z)) > room - WALL or p.length() < inner or p.distance_to(me) < 1.5:
		return false
	if absf(p.x) < LANDING and p.z < -room + LANDING:
		return false
	if taken.any(func(o: Vector3): return o.distance_to(p) < GAP):
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * (MineFloor.CELL + 0.4)
	q.shape = box
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), w.level.to_global(p + Vector3.UP * (box.size.y / 2.0 + 0.05)))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Le bloc i part du cœur du boss, en cloche, en culbutant, jusqu'à sa place.
func _throw(i: int) -> void:
	var body: StaticBody3D = _blocks[i].body
	var to := body.position
	var from := Vector3.UP * trial.block.size / 2.0
	body.position = from
	body.visible = true
	w.sfx.at("whoosh", w.level.to_global(from), -4.0, 0.15)
	var t := _tween()
	t.tween_method(_fly.bind(body, from, to), 0.0, 1.0, FLIGHT)
	t.tween_callback(_landed.bind(i))


func _fly(k: float, body: Node3D, from: Vector3, to: Vector3) -> void:
	body.position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * ARC
	body.rotation.x = k * TAU * 2.0
	body.rotation.z = k * TAU


func _landed(i: int) -> void:
	var body: StaticBody3D = _blocks[i].body
	body.rotation.x = 0.0
	body.rotation.z = 0.0
	_blocks[i].down = true
	var at := w.level.to_global(body.position)
	w.sfx.at("land", at, -4.0, 0.1)
	w.dust(at + Vector3.DOWN * MineFloor.CELL * 0.4, MineFloor.GREY)
	w.blocks.fall.crush(body.position, Vector3.ONE * MineFloor.CELL / 2.0, [body])


## Fin du tourbillon : le bloc du boss se pose, le premier bloc rougit.
func _stopped() -> void:
	_turning = false
	_spin.stop()
	trial.block.rotation.y = 0.0
	trial.block.settle()
	trial.lights.paint(BossTrial.ORANGE)
	_first()


## Le premier bloc : le repère s'allume, et la traînée part du bloc du boss ; il rougit à son arrivée.
func _first() -> void:
	w.hud.cue.color = BossTrial.CUE
	w.hud.cue.point(_first_spot)
	var to: Vector3 = _blocks[0].body.position
	var core := trial.block.position + Vector3.UP * trial.block.size / 2.0
	var out := Vector3(to.x - core.x, 0.0, to.z - core.z).normalized()
	var from := core + out * trial.block.size * 0.55 + Vector3.UP * trial.block.size * 0.15
	BossTrail.far(self, w, from, to, _around(from, to)).arrived.connect(_light.bind(0))


## Le bloc i rougit et devient cassable ; le premier lance le décompte.
func _light(i: int) -> void:
	if _over:
		return
	var b: Dictionary = _blocks[i]
	b.lit = true
	var m: StandardMaterial3D = _mat.duplicate()
	b.nubs.material_override = m
	var t := _tween()
	t.tween_method(_warm.bind(m), 0.0, 1.0, BossNubs.WARM).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		if is_instance_valid(b.nubs):
			b.nubs.material_override = _mat)
	TrialBlocks.arm(w, b.body, int(Economy.data.boss_block_hits), _broken.bind(i))
	if i == 0:
		hot = true


func _warm(k: float, m: StandardMaterial3D) -> void:
	m.albedo_color = BossNubs.BLACK.lerp(_mat.albedo_color, k)
	m.emission = m.albedo_color
	m.emission_energy_multiplier = _mat.emission_energy_multiplier * k


## Repère au-dessus du premier bloc, jusqu'à son premier coup.
func _first_spot() -> Variant:
	var b: Dictionary = _blocks[0]
	if b.broken or not is_instance_valid(b.body) or int(b.body.get_meta("hits", 0)) > 0:
		return null
	return b.body.global_position + Vector3.UP * 1.2


func _thud(point: Vector3) -> void:
	w.dust(point, MineFloor.GREY)
	w.sfx.hit(1, point)


## Bloc i cassé : la traînée file vers le plus proche de ceux qui restent ; le dernier : la suite.
func _broken(body: StaticBody3D, i: int) -> void:
	_blocks[i].broken = true
	var at := body.global_position
	GameState.journal.find("ore:red")
	w.dust(at, BossNubs.RED)
	w.dust(at, BossNubs.GLOW)
	w.sfx.at("clink", at, 4.0, 0.2)
	w.player.shake(0.2)
	if _over:
		return
	var rest := range(_blocks.size()).filter(func(k): return not _blocks[k].lit)
	if rest.is_empty():
		hot = false
		w.hud.cue.point(Callable())
		var t := _tween()
		t.tween_interval(REST)
		t.tween_callback(func() -> void:
			_over = true
			cleared.emit()
			queue_free())
		return
	var from := body.position
	var next: int = rest.reduce(func(a: int, b: int) -> int:
		return a if _blocks[a].body.position.distance_squared_to(from) <= _blocks[b].body.position.distance_squared_to(from) else b)
	var to: Vector3 = _blocks[next].body.position
	BossTrail.far(self, w, from, to, _around(from, to)).arrived.connect(_light.bind(next))


## Point de contrôle de la traînée de a vers b : en hauteur, et au large du bloc du boss si le trajet le traverse.
func _around(a: Vector3, b: Vector3) -> Vector3:
	var mid := (a + b) / 2.0
	var via := mid + Vector3.UP * 2.0
	var flat := Vector3(mid.x, 0.0, mid.z)
	var reach := trial.block.size * 0.71 + CLEAR
	if flat.length() < reach:
		var side := flat if flat.length() > 0.1 else Vector3(a.z - b.z, 0.0, b.x - a.x)
		side = side.normalized() * reach
		via.x = side.x
		via.z = side.z
	return via * 2.0 - mid  # la courbe passe par via à mi-chemin


func _blink() -> void:
	var k := smoothstep(-0.35, 0.35, sin(_t * TAU / BossNubs.BLINK))
	var c: Color = BossNubs.RED.lerp(BossNubs.GLOW, k)
	_mat.albedo_color = c
	_mat.emission = c
	_mat.emission_energy_multiplier = lerpf(0.6, 3.0, k)


func _process(delta: float) -> void:
	_t += delta
	_blink()


## Le joueur est chassé du tourbillon ; un bloc posé ne devient solide qu'une fois sa place libre.
func _physics_process(delta: float) -> void:
	if _over:
		return
	if _turning:
		var s := trial.block.size
		BlockFall.repel(w, s * 0.71 + BlockFall.BODY, s + 1.0, delta)
	var me := w.level.to_local(w.player.global_position)
	var half := MineFloor.CELL / 2.0 + BlockFall.BODY
	for b in _blocks:
		if not b.down or b.broken or b.body.collision_layer != 0:
			continue
		var d: Vector3 = me - b.body.position
		if absf(d.x) >= half or absf(d.z) >= half or d.y > 0.4:
			b.body.collision_layer = 1
