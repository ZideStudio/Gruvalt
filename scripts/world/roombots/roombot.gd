class_name Roombot
extends CharacterBody3D
## Roombot : petit robot rond qui ramasse les pépites au sol et les vide dans le collecteur (flotte : Roombots). Antenne
## verte tant qu'il a de la place, rouge une fois plein : il file au collecteur et « explose » devant sa gueule (couvercle
## soufflé, pépites projetées partout, qui filent ensuite au collecteur). On tient debout dessus : il porte le joueur, qui
## y monte en marchant dessus (RoombotRide). Un bloc qui lui tombe dessus
## l'éjecte (RoombotAir) ; il ne franchit pas les croix au sol (Roombots.route), contourne le joueur (RoombotAvoid), se
## range quand il n'y a rien à ramasser, antenne éteinte, et se débloque seul (RoombotEscape). Éteint à sa place pendant un boss, ou arrêté au terminal (brosse
## immobile). Visage : -z.

enum State { WAIT, AIR, SEEK, RETURN, DUMP, PARK }

const RADIUS := 0.45
const HEIGHT := 0.445  # dessus du couvercle : on y tient debout
const ACCEL := 8.0  # (m/s²)
const RETARGET := 0.25  # écart entre deux choix de cible (s)
const PICKUP := RADIUS + 0.15  # portée de l'aspiration, depuis son axe : jusque dans les coins de la salle
const DUMP_TIME := 0.9
const LAYER := 16  # calque des robots : hors des plateformes du joueur, que RoombotRide porte lui-même

var w: MineFloor
var fleet: Roombots
var state := State.PARK
var contents: Array = []  # pépites avalées : [matériau, valeur]
var target: Fragment
var cluster := Vector2i(9999, 9999)  # amas visé (intelligence 0)
var model := RoombotModel.new()
var escape := RoombotEscape.new()
var avoid := RoombotAvoid.new()
var air := RoombotAir.new()
var _goal := Vector2.ZERO  # destination, en xz de l'étage
var _think := 0.0
var _wait := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func setup(f: Roombots) -> void:
	fleet = f
	w = f.w
	escape.bot = self
	avoid.bot = self
	air.bot = self
	_think = randf() * RETARGET  # décisions des robots étalées sur les frames
	collision_layer = LAYER
	collision_mask = 1 | LAYER
	floor_snap_length = 0.15
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = HEIGHT / 2
	add_child(col)
	add_child(model)
	model.setup(w, f.nug_mat)
	set_meta("on_hit", air.bonk)


## Rangé à sa place, prêt (arrivée dans la salle).
func park(at: Vector2) -> void:
	position = Vector3(at.x, 0.0, at.y)
	rotation.y = PI / 2
	state = State.PARK
	_goal = at


func capacity() -> int:
	return int(GameState.value("roombot_size"))


func full() -> bool:
	return contents.size() >= capacity()


func _physics_process(delta: float) -> void:
	var carried := fleet.ride.on(self)  # avant que les robots ne bougent
	if fleet.asleep:  # boss en cours : éteint, à sa place
		fleet.ride.climb(self)
		model.light(false, true, delta)
		return
	match state:
		State.WAIT:
			_wait -= delta
			if _wait <= 0.0:
				visible = true
				state = State.AIR
		State.AIR:
			air.fly(delta)
		State.DUMP:
			_wait -= delta
			_drive(delta, Vector2.ZERO, carried)
			if _wait <= 0.0:
				state = State.SEEK
				_think = 0.0
		_:
			_think -= delta
			if _think <= 0.0:
				_think = RETARGET
				_decide()
			var want := _steer(delta)
			if state != State.AIR:  # sauté hors de ce qui le retenait (RoombotEscape)
				_drive(delta, want, carried)
	model.light(full(), _resting(), delta)


## Rangé à sa place.
func _resting() -> bool:
	return state == State.PARK and _goal.distance_to(_flat()) < 0.2


## Choix du moment : se ranger (rien à ramasser, ou une épreuve), rentrer se vider (plein, ou plus rien à prendre),
## ou viser une pépite (RoombotBrain.pick, selon l'intelligence ; presque plein, rien sur son chemin : il rentre).
func _decide() -> void:
	var p := _flat()
	if fleet.calm():
		state = State.PARK
		_goal = fleet.slot(self)
		return
	if not full():
		target = fleet.brain.pick(self, p)
	if target and not full():
		state = State.SEEK
		_goal = fleet.where(target)
	elif contents.is_empty():
		state = State.PARK
		_goal = fleet.slot(self)
	else:
		state = State.RETURN
		_goal = fleet.queue_spot(self, p)  # file d'attente : le premier se vide, les autres attendent derrière
		if fleet.first(self) and p.distance_to(_goal) < 0.6 and w.collector.powered:
			_dump()


## Vitesse voulue vers la destination : contournement des croix (Roombots.route), écart avec les autres robots,
## ralenti à l'arrivée, le joueur contourné (RoombotAvoid) ; détour ou saut quand il est bloqué (RoombotEscape).
func _steer(delta: float) -> Vector2:
	var p := _flat()
	var far := _goal.distance_to(p)
	var want := Vector2.ZERO
	if (state == State.PARK or state == State.RETURN and not fleet.first(self)) and far < 0.15:  # rangé, ou en file
		rotation.y = lerp_angle(rotation.y, PI / 2, delta * 4)
		avoid.yielding = false
	else:
		var to := fleet.paths.route(p, _goal) - p
		var dir := escape.steer(to.normalized() if to.length() > 0.05 else Vector2.ZERO, delta)
		dir = (dir + fleet.spacing(self)).limit_length(1.0)
		var speed := GameState.value("roombot_speed")
		if state != State.SEEK:
			speed *= clampf(far / 1.2, 0.2, 1.0)
		want = avoid.steer(dir, p, _goal, speed) * speed
	escape.check(delta, p, want)
	return want


## carried : le joueur se tient dessus (RoombotRide.on), il suit le déplacement au plus près.
func _drive(delta: float, want: Vector2, carried: bool) -> void:
	var v := Vector2(velocity.x, velocity.z).move_toward(want, ACCEL * delta)
	velocity.x = v.x
	velocity.z = v.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	var before := global_position
	move_and_slide()
	if carried:
		fleet.ride.carry(global_position - before)
	else:
		fleet.ride.climb(self)
	if v.length() > 0.3:
		rotation.y = lerp_angle(rotation.y, atan2(-v.x, -v.y), delta * 6)
	model.roll(delta, v.length(), not (GameState.roombots_off and _resting()))
	_collect()


## Avale les pépites visables sous lui (Roombots.takes), jusqu'à être plein ; arrêté au terminal, plus rien.
func _collect() -> void:
	if full() or GameState.roombots_off or not fleet.brain.near(_flat()):  # rien de relevé autour : pas de requête
		return
	var origin := w.level.global_position
	var p := global_position - origin
	var at := Vector2(p.x, p.z)
	var frame := Engine.get_physics_frames()
	for f in w.frags.in_sphere(global_position + Vector3.UP * HEIGHT / 2.0, PICKUP + HEIGHT, 64):
		var q := f.global_position - origin
		if at.distance_squared_to(Vector2(q.x, q.z)) > PICKUP * PICKUP or not fleet.takes(f, frame):
			continue
		var dy := f.global_position.y - global_position.y
		if dy < -0.3 or dy > HEIGHT + 0.4:
			continue
		f.deactivate()  # tout de suite : un vidage de la même frame pourrait la reprendre au pool
		contents.append([f.mat, f.value])
		model.add(Economy.color(f.mat))
		w.sfx.at("pick", global_position, -16.0, 0.2)
		if full():
			w.sfx.at("full", global_position, -10.0)
			_think = 0.0
			return


## Devant le collecteur : le couvercle saute, les pépites partent en gerbe, puis filent à la gueule (Roombots.home).
func _dump() -> void:
	state = State.DUMP
	_wait = DUMP_TIME
	GameState.journal.record("roombot", "", contents.size())
	target = null
	model.pop()
	model.clear()
	var top := global_position + Vector3.UP * (HEIGHT + 0.2)
	w.sfx.at("break", top, -8.0, 0.1)
	w.sfx.at("whoosh", top, -6.0, 0.1)
	w.dust(top, Color(0.6, 0.6, 0.62))
	for c in contents:
		var a := randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var vel := out * randf_range(1.5, 4.0) + Vector3.UP * randf_range(3.5, 6.5)
		fleet.home(w.spawn_fragment(c[0], c[1], top + out * randf_range(0.0, 0.25) + Vector3.UP * randf() * 0.3, vel))
	contents.clear()


## Posé après un vol (RoombotAir) : il repart chercher.
func landed() -> void:
	state = State.SEEK
	velocity = Vector3.ZERO
	_think = 0.0


func _flat() -> Vector2:
	var p := global_position - w.level.global_position
	return Vector2(p.x, p.z)
