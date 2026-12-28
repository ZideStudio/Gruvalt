class_name Roombots
extends Node
## Flotte des Roombots de la salle, nœud de l'étage (ni au 0, ni dans les salles voisines) : autant de
## robots que l'amélioration "roombot_count" (une fois "roombot" acheté), rangés entre le terminal et le mur de
## l'ascenseur dès l'arrivée ; chaque robot acheté ensuite sort de la livraison (Dispenser). Elle tient les pépites qu'ils peuvent
## viser (au sol, dans la salle, hors des croix), leur choix selon l'intelligence, leur route autour des croix, et guide
## vers le collecteur les pépites qu'ils vident. Une épreuve, ou l'arrêt au terminal (GameState.roombots_off), les renvoie
## à leur place ; sur un boss pas encore battu, ils restent éteints à leur place. Une pépite hors d'atteinte est
## abandonnée par tous tant qu'elle ne bouge pas (RoombotEscape).

const LIFT := 0.35  # gerbe d'un vidage avant que ses pépites filent au collecteur (s)
const HOMING := 6.0  # au-delà (s), une pépite vidée qui n'est pas arrivée redevient libre
const CLUSTER := 4.0  # côté des amas de l'intelligence 0 (m)
const SPACE := 1.4  # distance gardée entre deux robots (m)
const MOVED := 0.5  # une pépite abandonnée qui a bougé d'autant redevient visable (m)
const SCAN := 8  # frames physiques d'un relevé complet des pépites visables (des milliers au sol en phase 3)

var w: MineFloor
var floor_num := 0
var bots: Array[Roombot] = []
var ride := RoombotRide.new()  # le joueur debout sur un robot
var asleep := false  # boss en cours : robots éteints
var cross := 0.0  # demi-côté du carré des croix au sol, centré sur la salle : les pépites dedans restent au joueur
var paths := RoombotRoute.new()  # routes autour du carré des croix
var room := 0.0  # demi-côté de la salle
var nug_mat: StandardMaterial3D  # pépites miniatures, colorées par instance
var targets: Array = []  # pépites visables : [Fragment, xz dans l'étage, valeur], refaites en SCAN frames
var claims := {}  # pépite -> robot qui la vise (intelligence 3)
var lost := {}  # pépites abandonnées, hors d'atteinte -> où elles étaient (xz)
var _homing: Array = []  # pépites vidées : [Fragment, temps écoulé]
var _scan := 0  # prochaine place du pool à relever
var _next: Array = []  # relevé en cours (targets : le dernier complet)
var queue: Array = []  # file au collecteur : le premier se vide (ou se vide déjà), les autres attendent derrière lui


## Skin porté changé (Cosmetics) : toute la flotte se rhabille.
func reskin() -> void:
	for b in bots:
		if is_instance_valid(b):
			SkinPalettes.dress(b.model.w, b.model, "roombot")


static func build(w: MineFloor, n: int, r: float) -> Roombots:
	var fleet := Roombots.new()
	fleet.w = w
	fleet.floor_num = w.level_floor
	fleet.ride.fleet = fleet
	fleet.cross = n * MineFloor.CELL / 2.0 + FloorLights.MARGIN
	fleet.room = r
	fleet.paths.half = fleet.cross + Roombot.RADIUS + 0.1
	fleet.paths.room = r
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


## Robot acheté, soufflé hors de la goulotte de la livraison (Dispenser) : il rebondit puis se met en route.
func launch(at: Vector3, vel: Vector3) -> void:
	if bots.size() < wanted():
		_add().launch(at, vel)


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
	var coming := w.dispenser.count("roombot") if is_instance_valid(w.dispenser) else 0
	if bots.size() + coming < wanted() and is_instance_valid(w.dispenser):  # achat : il sortira de la livraison
		w.dispenser.deliver("roombot")
	_guide(delta)
	for k in range(queue.size() - 1, -1, -1):  # sorti de la file : vidé, rangé par une épreuve, éjecté
		if queue[k].state != Roombot.State.RETURN and queue[k].state != Roombot.State.DUMP:
			queue.remove_at(k)
	if bots.is_empty() or GameState.roombots_off:
		targets.clear()
		_next.clear()
		_scan = 0
		return
	# Relevé par tranches du pool, un tour en SCAN frames : des milliers de pépites, sans à-coup.
	var frame := Engine.get_physics_frames()
	var origin := w.level.global_position
	var n := w.pool.size()
	var end := mini(n, _scan + ceili(float(n) / SCAN))
	for i in range(_scan, end):
		var f := w.pool[i]
		if takes(f, frame):
			var p := f.global_position - origin
			lost.erase(f)  # abandonnée mais déplacée depuis (takes) : elle redevient visable
			_next.append([f, Vector2(p.x, p.z), f.value])
	_scan = end
	if _scan >= n:
		targets = _next
		_next = []
		_scan = 0


## Pépite qu'un robot peut prendre : posée dans la salle hors des croix, ni tenue, ni tirée, ni abandonnée sur place.
func takes(f: Fragment, frame: int) -> bool:
	if not f.active or frame - f.claimed < 3 or frame - f.towed < 3 or f in w.player.held:
		return false
	var p := f.global_position - w.level.global_position
	var at := Vector2(p.x, p.z)
	if p.y > 0.6 or p.y < -0.5 or not _free(at):
		return false
	return not lost.has(f) or at.distance_to(lost[f]) >= MOVED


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
	if f == null:  # plafond de pépites : fondue dans une voisine (FragmentPool.spawn)
		return
	f.claimed = Engine.get_physics_frames()
	_homing.append([f, 0.0])


## Une épreuve est en cours, ou ils sont arrêtés au terminal : tous rangés.
func calm() -> bool:
	return GameState.roombots_off or is_instance_valid(w.trials.current)


## Pépite hors d'atteinte : plus visée par aucun robot tant qu'elle reste là.
func abandon(f: Fragment) -> void:
	lost[f] = where(f)


## Place de rangement du robot b : en rang entre le terminal et le mur de l'ascenseur.
func slot(b: Roombot) -> Vector2:
	return Vector2(room - 2.4, -3.8 - maxi(bots.find(b), 0) * (SPACE + 0.1))  # plus que SPACE : ils ne se poussent pas


## Où se vider : face à la gueule du collecteur, contre le mur gauche.
func dump_spot() -> Vector2:
	return Vector2(-room + Collector.D + 1.1, 0.0)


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
	var pool := targets.filter(func(t): return t[0].active and not t[0] in w.player.held and not b.escape.banned(t[0], now))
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
