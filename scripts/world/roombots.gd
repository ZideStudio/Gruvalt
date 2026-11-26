class_name Roombots
extends Node
## Flotte des Roombots de la salle, nœud de l'étage (ni au 0, ni dans les salles voisines) : autant de
## robots que l'amélioration "roombot_count" (une fois "roombot" acheté), rangés entre le terminal et le mur de
## l'ascenseur dès l'arrivée ; chaque robot acheté ensuite tombe de l'extracteur. Elle tient les pépites qu'ils peuvent
## viser (au sol, dans la salle, hors des croix), leur choix selon l'intelligence, leur route autour des croix, et guide
## vers le collecteur les pépites qu'ils vident. Un événement les renvoie à leur place ; sur un boss pas encore battu,
## ils restent éteints à leur place.

const LIFT := 0.35  # gerbe d'un vidage avant que ses pépites filent au collecteur (s)
const HOMING := 6.0  # au-delà (s), une pépite vidée qui n'est pas arrivée redevient libre
const DROP_GAP := 0.9  # écart entre deux robots largués (s)
const CLUSTER := 4.0  # côté des amas de l'intelligence 0 (m)
const SPACE := 1.4  # distance gardée entre deux robots (m)

var w: MineFloor
var floor_num := 0
var bots: Array[Roombot] = []
var ride := RoombotRide.new()  # le joueur debout sur un robot
var asleep := false  # boss en cours : robots éteints
var cross := 0.0  # demi-côté du carré des croix au sol, centré sur la salle : les pépites dedans restent au joueur
var half := 0.0  # demi-côté du carré interdit à l'axe d'un robot (croix + son rayon)
var room := 0.0  # demi-côté de la salle
var nug_mat: StandardMaterial3D  # pépites miniatures, colorées par instance
var targets: Array = []  # pépites visables : [Fragment, xz dans l'étage, valeur], refaites à chaque frame physique
var claims := {}  # pépite -> robot qui la vise (intelligence 3)
var _homing: Array = []  # pépites vidées : [Fragment, temps écoulé]
var queue: Array = []  # file au collecteur : le premier se vide (ou se vide déjà), les autres attendent derrière lui
var _drop_wait := 0.0


static func build(w: MineFloor, n: int, r: float) -> Roombots:
	var fleet := Roombots.new()
	fleet.w = w
	fleet.floor_num = w.level_floor
	fleet.ride.fleet = fleet
	fleet.cross = n * MineFloor.CELL / 2.0 + FloorLights.MARGIN
	fleet.half = fleet.cross + Roombot.RADIUS + 0.1
	fleet.room = r
	fleet.process_physics_priority = -1  # cibles à jour avant que les robots ne bougent
	w.level.add_child(fleet)
	return fleet


func _ready() -> void:
	nug_mat = w.material(Color.WHITE).duplicate() as StandardMaterial3D
	nug_mat.vertex_color_use_as_albedo = true
	asleep = _sleeping()
	for i in wanted():
		var b := _add()
		b.park(slot(b))


func _sleeping() -> bool:
	return Economy.is_boss(floor_num) and not GameState.boss_beaten(floor_num)


## Robots achetés (0 tant que le Roombot n'est pas activé).
static func wanted() -> int:
	return int(GameState.value("roombot_count")) if GameState.level("roombot") > 0 else 0


func _add() -> Roombot:
	var b := Roombot.new()
	w.level.add_child(b)
	bots.append(b)
	b.setup(self)
	return b


func _physics_process(delta: float) -> void:
	asleep = _sleeping()
	if asleep:
		targets.clear()
		return
	if bots.size() < wanted():  # achat : le nouveau robot tombe de l'extracteur
		_drop_wait -= delta
		if _drop_wait <= 0.0:
			_drop_wait = DROP_GAP
			w.extractor.spit()
			_add().drop()
	_guide(delta)
	for k in range(queue.size() - 1, -1, -1):  # sorti de la file : vidé, rangé par un événement, éjecté
		if queue[k].state != Roombot.State.RETURN and queue[k].state != Roombot.State.DUMP:
			queue.remove_at(k)
	targets.clear()
	if bots.is_empty():
		return
	var held := {}
	for h in w.player.held:
		held[h] = true
	var frame := Engine.get_physics_frames()
	var origin := w.level.global_position
	for f in w.pool:
		if not f.active or held.has(f) or frame - f.claimed < 3 or frame - f.towed < 3:
			continue
		var p := f.global_position - origin
		if p.y > 0.6 or p.y < -0.5 or not _free(Vector2(p.x, p.z)):
			continue
		targets.append([f, Vector2(p.x, p.z), f.value])


## Pépite que peut viser un robot : dans la salle, hors du carré des croix.
func _free(p: Vector2) -> bool:
	var edge := room - 0.03  # jusqu'au pied des murs
	if absf(p.x) > edge or absf(p.y) > edge:
		return false
	return absf(p.x) > cross + 0.1 or absf(p.y) > cross + 0.1


## Pépites vidées : une gerbe, puis droit vers la gueule du collecteur ; ni les robots ni le collecteur de stockage ne
## les reprennent en route (claimed).
func _guide(delta: float) -> void:
	if _homing.is_empty():
		return
	var frame := Engine.get_physics_frames()
	var mouth := w.collector.mouth()
	var speed: float = Economy.data.collector_speed * 1.5
	for k in range(_homing.size() - 1, -1, -1):
		var h: Array = _homing[k]
		var f: Fragment = h[0]
		h[1] += delta
		if not f.active or h[1] > HOMING:
			_homing.remove_at(k)
			continue
		f.claimed = frame
		if h[1] < LIFT:
			continue
		var to := mouth - f.global_position
		if to.length() > 2.0:
			to.y += minf(to.length() * Collector.LIFT, 3.0)
		f.linear_velocity = to.normalized() * speed
		f.towed = frame


func home(f: Fragment) -> void:
	f.claimed = Engine.get_physics_frames()
	_homing.append([f, 0.0])


## Un événement est en cours : tous rangés.
func calm() -> bool:
	return is_instance_valid(w.events.current)


## Place de rangement du robot b : en rang entre le terminal et le mur de l'ascenseur.
func slot(b: Roombot) -> Vector2:
	return Vector2(room - 2.4, -3.8 - maxi(bots.find(b), 0) * (SPACE + 0.1))  # plus que SPACE : ils ne se poussent pas


## Où se vider : face à la gueule du collecteur, contre le mur gauche.
func dump_spot() -> Vector2:
	return Vector2(-room + Collector.D * GameState.value("collector_size") + 1.1, 0.0)


## Place du robot b (en p) dans la file du collecteur, alignée derrière le point de vidage. Il n'y entre qu'en
## arrivant au bout : l'ordre est celui des arrivées, pas des départs.
func queue_spot(b: Roombot, p: Vector2) -> Vector2:
	var k := queue.find(b)
	if k >= 0:
		return _queued(k)
	var end := _queued(queue.size())
	if p.distance_to(end) < 1.0:
		queue.append(b)
	return end


func _queued(k: int) -> Vector2:
	return dump_spot() + Vector2(k * (SPACE + 0.1), 0.0)


func first(b: Roombot) -> bool:
	return not queue.is_empty() and queue[0] == b


func where(f: Fragment) -> Vector2:
	var p := f.global_position - w.level.global_position
	return Vector2(p.x, p.z)


## Pépite à viser selon l'intelligence : 0, au hasard dans un amas ; 1, la plus proche ; 2, la plus proche en comptant
## sa valeur ; 3, de même, d'abord dans sa zone (un secteur de la salle par robot) et jamais celle d'un autre.
func pick(b: Roombot, p: Vector2) -> Fragment:
	var brain := int(GameState.value("roombot_brain"))
	var now := Time.get_ticks_msec()
	var pool := targets.filter(func(t): return t[0].active and not b.banned(t[0], now))
	if brain >= 3:
		pool = pool.filter(func(t): return _mine(t[0], b))
	if brain == 0:
		var keys := {}
		for t in pool:
			keys[_cluster(t[1])] = true
		if keys.is_empty():
			return null
		if not keys.has(b.cluster):
			b.cluster = keys.keys().pick_random()
		pool = pool.filter(func(t): return _cluster(t[1]) == b.cluster)
	var zone := bots.find(b) if brain >= 3 and bots.size() > 1 else -1
	var best: Fragment = null
	for pass_k in (2 if zone >= 0 else 1):
		var score := INF
		for t in pool:
			if pass_k == 0 and zone >= 0 and _sector(t[1]) != zone:
				continue
			var s: float = p.distance_to(t[1])
			if brain >= 2:
				s /= 1.0 + 0.6 * log(maxf(t[2], 1.0))
			if s < score:
				score = s
				best = t[0]
		if best:
			break
	if best and brain >= 3:
		claims[best] = b
	return best


func _mine(f: Fragment, b: Roombot) -> bool:
	var owner: Roombot = claims.get(f)
	return owner == null or owner == b or not is_instance_valid(owner) or owner.target != f


func _cluster(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CLUSTER), floori(p.y / CLUSTER))


func _sector(p: Vector2) -> int:
	return int((p.angle() + PI) / TAU * bots.size()) % bots.size()


## Écart avec les autres robots posés : poussée vers l'extérieur, d'autant plus forte qu'ils sont près.
func spacing(b: Roombot) -> Vector2:
	var out := Vector2.ZERO
	for o in bots:
		if o == b or o.state == Roombot.State.AIR or o.state == Roombot.State.WAIT:
			continue
		var d := Vector2(b.position.x - o.position.x, b.position.z - o.position.z)
		var l := d.length()
		if l < SPACE and l > 0.01:
			out += d / l * (SPACE - l) * 1.2
	return out


## Prochain point de passage de p vers goal (xz de l'étage) : jamais au travers du carré des croix ; il le contourne
## par le coin le plus court, et s'il se retrouve dedans (largué, éjecté), il en sort par le bord le plus proche.
func route(p: Vector2, goal: Vector2) -> Vector2:
	var edge := room - Roombot.RADIUS - 0.03  # au contact des murs, pas au travers : il aspire jusqu'à leur pied
	goal = goal.clamp(Vector2(-edge, -edge), Vector2(edge, edge))
	if absf(p.x) < half and absf(p.y) < half:
		return _edge(p, half + 0.6)
	if absf(goal.x) < half and absf(goal.y) < half:  # au bord du carré, au plus près
		goal = _edge(goal, half)
	if not _crosses(p, goal):
		return goal
	var best := goal
	var length := INF
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var c := Vector2(sx, sy) * (half + 0.7)
			if _crosses(p, c):
				continue
			var l := p.distance_to(c) + c.distance_to(goal)
			if l < length:
				length = l
				best = c
	return best


## Point du bord du carré de demi-côté h le plus proche de p (pris dedans).
static func _edge(p: Vector2, h: float) -> Vector2:
	if absf(p.x) > absf(p.y):
		return Vector2(h if p.x >= 0.0 else -h, p.y)
	return Vector2(p.x, h if p.y >= 0.0 else -h)


## Le segment a-b passe dans le carré interdit (Liang-Barsky).
func _crosses(a: Vector2, b: Vector2) -> bool:
	var h := half - 0.02
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for axis in 2:
		if absf(d[axis]) < 0.00001:
			if absf(a[axis]) >= h:
				return false
			continue
		var ta := (-h - a[axis]) / d[axis]
		var tb := (h - a[axis]) / d[axis]
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
		if t0 >= t1:
			return false
	return true


## Blocs posés dans la boîte (centre global, demi-tailles) : les robots dessous sont éjectés, à l'opposé du centre.
func crush(center: Vector3, size: Vector3) -> void:
	if asleep:
		return
	for b in bots:
		if b.state == Roombot.State.WAIT:
			continue
		var d := b.global_position - center
		if absf(d.x) >= size.x + Roombot.RADIUS * 0.8 or absf(d.z) >= size.z + Roombot.RADIUS * 0.8:
			continue
		if d.y >= size.y - 0.05 or d.y < -size.y - Roombot.HEIGHT:
			continue
		var out := Vector3(b.position.x, 0, b.position.z)
		b.eject(out.normalized() if out.length_squared() > 0.01 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU))
