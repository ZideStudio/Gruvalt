class_name CabinPurge
extends RefCounted
## Bouches d'aspiration au ras du sol de la cabine (fond et côtés, pas la porte). Avant chaque trajet, portes
## fermées, elles avalent les pépites restées dans la cabine, même tenues en main : les pépites ne voyagent pas
## d'un étage à l'autre (seul le sac les emporte). Détruites comme au collecteur, sans rapporter d'argent.

const PULL := 5.0  # vitesse d'aspiration (m/s)
const RATE := 25.0  # pépites happées par seconde, au moins
const SPAN := 1.6  # toutes happées en ce temps au plus : le débit monte quand elles sont nombreuses
const MAX_TIME := 4.0  # garde-fou : au-delà, les retardataires sont détruites sur place

var e: Elevator
var vents: Array[CPUParticles3D] = []
var mouths: Array[Vector3] = []  # bouches, en coordonnées de la cabine
var busy := false  # aspiration en cours


func _init(elevator: Elevator, w: MineFloor) -> void:
	e = elevator
	var h := Elevator.HALF
	var face := ElevatorCabin.WALL + ElevatorCabin.PANEL + 0.006
	var grille := w.material(Color(0.04, 0.04, 0.05))
	var bars := w.surface("steel", Color(0.6, 0.62, 0.65))
	for spot in [[Vector3(0, 0.13, -h.z + face), Vector3.BACK], [Vector3(-h.x + face, 0.13, 0), Vector3.RIGHT],
			[Vector3(h.x - face, 0.13, 0), Vector3.LEFT]]:
		var pos: Vector3 = spot[0]
		var n: Vector3 = spot[1]
		var along := n.cross(Vector3.UP).abs()
		w.box(e.cabin, along * 0.5 + Vector3.UP * 0.08 + n.abs() * 0.012, pos, grille)
		for k in 3:
			w.box(e.cabin, along * 0.48 + Vector3.UP * 0.008 + n.abs() * 0.006, pos + Vector3.UP * (k - 1) * 0.022 + n * 0.008, bars)
		mouths.append(pos)
		var draft := CPUParticles3D.new()
		draft.mesh = w.cube(0.02)
		draft.material_override = w.material(Color(0.6, 0.6, 0.62))
		draft.amount = 16
		draft.lifetime = 0.45
		draft.emitting = false
		draft.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		draft.emission_box_extents = along * 0.25 + Vector3.UP * 0.05 + n.abs() * 0.15
		draft.direction = -n
		draft.spread = 10
		draft.gravity = Vector3.ZERO
		draft.initial_velocity_min = 1.0
		draft.initial_velocity_max = 1.6
		draft.position = pos + n * 0.45
		e.cabin.add_child(draft)
		vents.append(draft)


## Coroutine : rend la main une fois la cabine vide de pépites (tout de suite s'il n'y en a pas). Une à une, la
## plus proche d'une bouche d'abord : happée, elle traverse les autres, si bien qu'un tas ne bouche plus rien.
func run() -> void:
	var w := e.world
	var waiting: Array = w.pool.filter(func(f): return f.active and _inside(f))
	if waiting.is_empty():
		return
	busy = true
	for f in waiting:
		w.player.held.erase(f)
	for v in vents:
		v.emitting = true
	var rate := maxf(RATE, waiting.size() / SPAN)
	var flying: Array = []
	var due := 1.0  # pépites à happer, cumulées (la première part aussitôt)
	var t := 0.0
	while not (waiting.is_empty() and flying.is_empty()) and t < MAX_TIME:
		while due >= 1.0 and not waiting.is_empty():
			var f: Fragment = _closest(waiting)
			waiting.erase(f)
			if f.active and _inside(f):  # pas une pépite du pool repartie ailleurs
				due -= 1.0
				f.collision_layer = 0
				f.collision_mask = 0
				f.gravity_scale = 0.0
				flying.append(f)
		for f in flying.duplicate():
			var to: Vector3 = e.cabin.to_global(_nearest(e.cabin.to_local(f.global_position))) - f.global_position
			if not f.active or to.length() < 0.2:
				_destroy(f)
				flying.erase(f)
			else:
				f.linear_velocity = to.normalized() * PULL
		await w.get_tree().physics_frame
		var dt := w.get_physics_process_delta_time()
		t += dt
		due += rate * dt
	for f in waiting + flying:
		_destroy(f)
	for v in vents:
		v.emitting = false
	busy = false


## Pépites posées dans la cabine (pas celles qu'on y tient en main) ; une pépite fusionnée en vaut plusieurs.
func count() -> int:
	var n := 0
	for f in e.world.pool:
		if f.active and _inside(f) and not f in e.world.player.held:
			n += f.count
	return n


func _inside(f: Fragment) -> bool:
	var p := e.cabin.to_local(f.global_position)
	return absf(p.x) < Elevator.HALF.x and absf(p.z) < Elevator.HALF.z and p.y > -0.2 and p.y < Elevator.HALF.y


func _closest(bits: Array) -> Fragment:
	var best: Fragment = bits[0]
	var d := INF
	for f in bits:
		var p := e.cabin.to_local(f.global_position)
		var k := _nearest(p).distance_to(p)
		if k < d:
			d = k
			best = f
	return best


## Bouche la plus proche de at (repère du monde), dans le repère du monde (ToolStrip au 0).
func mouth_near(at: Vector3) -> Vector3:
	return e.cabin.to_global(_nearest(e.cabin.to_local(at)))


func _nearest(p: Vector3) -> Vector3:
	var best := mouths[0]
	for m in mouths:
		if m.distance_to(p) < best.distance_to(p):
			best = m
	return best


func _destroy(f: Fragment) -> void:
	if f.active:
		e.world.dust(f.global_position, Economy.color(f.mat))
		f.deactivate()
