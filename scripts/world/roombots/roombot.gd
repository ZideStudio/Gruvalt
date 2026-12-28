class_name Roombot
extends CharacterBody3D
## Roombot : petit robot rond qui ramasse les pépites au sol et les vide dans le collecteur (flotte : Roombots). Antenne
## verte tant qu'il a de la place, rouge une fois plein : il file au collecteur et « explose » devant sa gueule (couvercle
## soufflé, pépites projetées partout, qui filent ensuite au collecteur). On tient debout dessus : il porte le joueur, et
## passe sous lui s'il est sur sa route (le joueur y monte de lui-même : RoombotRide). Un bloc qui lui tombe dessus
## l'éjecte ; il ne franchit pas les croix au sol (Roombots.route), se range quand il n'y a rien à ramasser, antenne
## éteinte, et se débloque seul (RoombotEscape). Éteint à sa place pendant un boss, ou arrêté au terminal (brosse
## immobile). Visage : -z.

enum State { WAIT, AIR, SEEK, RETURN, DUMP, PARK }

const RADIUS := 0.45
const HEIGHT := 0.445  # dessus du couvercle : on y tient debout
const ACCEL := 8.0  # (m/s²)
const BOUNCE := 0.5  # part de la vitesse gardée à chaque rebond
const SETTLE := 1.8  # en deçà (m/s), il ne rebondit plus : posé
const RETARGET := 0.25  # écart entre deux choix de cible (s)
const PICKUP := RADIUS + 0.15  # portée de l'aspiration, depuis son axe : jusque dans les coins de la salle
const EJECT := Vector2(9.0, 6.0)  # éjection par un bloc : vitesse horizontale, verticale (m/s)
const GHOST := 0.4  # éjecté : traverse tout ce temps, pour sortir de la grille (s)
const DUMP_TIME := 0.9
const LAYER := 16  # calque des robots : hors des plateformes du joueur, que RoombotRide porte lui-même
const HOP := 1.1  # durée d'un saut hors de ce qui le retient (s)

var w: MineFloor
var fleet: Roombots
var state := State.PARK
var contents: Array = []  # pépites avalées : [matériau, valeur]
var target: Fragment
var cluster := Vector2i(9999, 9999)  # amas visé (intelligence 0)
var model := RoombotModel.new()
var escape := RoombotEscape.new()
var _goal := Vector2.ZERO  # destination, en xz de l'étage
var _think := 0.0
var _ghost := 0.0
var _wait := 0.0
var _spin := Vector3.ZERO  # culbute en l'air (axe × vitesse)
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func setup(f: Roombots) -> void:
	fleet = f
	w = f.w
	escape.bot = self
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
	set_meta("on_hit", _bonk)


## Rangé à sa place, prêt (arrivée dans la salle).
func park(at: Vector2) -> void:
	position = Vector3(at.x, 0.0, at.y)
	rotation.y = PI / 2
	state = State.PARK
	_goal = at


## Sorti de la livraison (Dispenser) : né réduit dans la goulotte, il grandit en vol, culbute, rebondit puis se pose.
func launch(at: Vector3, vel: Vector3) -> void:
	global_position = at
	state = State.AIR
	velocity = vel
	_tumble(3.0)
	_ghost = 0.3  # le temps de quitter la borne
	collision_mask = 0
	model.scale = Vector3.ONE * 0.3
	model.create_tween().tween_property(model, "scale", Vector3.ONE, ToolItem.GROW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Un bloc lui tombe dessus : projeté hors de la grille, en culbutant.
func eject(out: Vector3) -> void:
	if state == State.AIR and _ghost > 0.0:
		return
	state = State.AIR
	velocity = out * EJECT.x + Vector3.UP * EJECT.y
	_ghost = GHOST
	collision_mask = 0
	_tumble(9.0)
	w.sfx.at("land", global_position, -8.0, 0.15)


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
			_fly(delta)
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
## ou viser une pépite (Roombots.pick, selon l'intelligence).
func _decide() -> void:
	var p := _flat()
	if fleet.calm():
		state = State.PARK
		_goal = fleet.slot(self)
		return
	if not full():
		target = fleet.pick(self, p)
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
## ralenti à l'arrivée ; détour ou saut quand il est bloqué (RoombotEscape).
func _steer(delta: float) -> Vector2:
	var p := _flat()
	var far := _goal.distance_to(p)
	var want := Vector2.ZERO
	if (state == State.PARK or state == State.RETURN and not fleet.first(self)) and far < 0.15:  # rangé, ou en file
		rotation.y = lerp_angle(rotation.y, PI / 2, delta * 4)
	else:
		var to := fleet.paths.route(p, _goal) - p
		var dir := escape.steer(to.normalized() if to.length() > 0.05 else Vector2.ZERO, delta)
		dir = (dir + fleet.spacing(self)).limit_length(1.0)
		var speed := GameState.value("roombot_speed")
		if state != State.SEEK:
			speed *= clampf(far / 1.2, 0.2, 1.0)
		want = dir * speed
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
	if full() or GameState.roombots_off:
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


## En l'air (largué, éjecté, frappé) : il culbute, rebondit au sol de moins en moins haut, puis se pose à plat.
func _fly(delta: float) -> void:
	velocity.y -= _gravity * delta
	if _spin != Vector3.ZERO:
		model.rotate(_spin.normalized(), _spin.length() * delta)
	if _ghost > 0.0:
		_ghost -= delta
		global_position += velocity * delta
		if _ghost <= 0.0:
			collision_mask = 1 | LAYER
		return
	var hit := move_and_collide(velocity * delta)
	if global_position.y < w.level.global_position.y - 3.0:  # passé à travers le sol : remis à sa place
		park(fleet.slot(self))
		_land()
		return
	if hit == null:
		return
	var n := hit.get_normal()
	if n.y < 0.6:  # mur
		velocity = velocity.bounce(n)
		velocity.x *= BOUNCE
		velocity.z *= BOUNCE
		return
	if -velocity.y > SETTLE:
		velocity.y = -velocity.y * BOUNCE
		velocity.x *= 0.7
		velocity.z *= 0.7
		_spin *= 0.6
		w.sfx.at("land", global_position, -18.0, 0.2)
		return
	_land()


func _land() -> void:
	state = State.SEEK
	velocity = Vector3.ZERO
	_spin = Vector3.ZERO
	_think = 0.0
	model.create_tween().tween_property(model, "quaternion", Quaternion.IDENTITY, 0.25)


## Saut par-dessus ce qui le retient, jusqu'en to (xz de l'étage) : il traverse tout pendant la montée et presque
## toute la descente.
func hop(to: Vector2) -> void:
	var d := to - _flat()
	state = State.AIR
	target = null
	velocity = Vector3(d.x, 0, d.y) / HOP + Vector3.UP * _gravity * HOP / 2
	_ghost = HOP * 0.8
	collision_mask = 0
	_tumble(4.0)
	w.sfx.at("whoosh", global_position, -10.0, 0.15)


func _tumble(rate: float) -> void:
	_spin = Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)).normalized() * rate


## Frappé à la pioche : petit bond à l'écart du joueur.
func _bonk(_at: Vector3) -> void:
	if state == State.AIR or state == State.WAIT:
		return
	var away := global_position - w.player.global_position
	away.y = 0.0
	state = State.AIR
	velocity = away.normalized() * 2.5 + Vector3.UP * 3.5
	_tumble(4.0)
	w.sfx.at("clink", global_position, -4.0, 0.15)


func _flat() -> Vector2:
	var p := global_position - w.level.global_position
	return Vector2(p.x, p.z)
