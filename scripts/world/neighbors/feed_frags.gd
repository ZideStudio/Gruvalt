class_name FeedFrags
extends RefCounted
## Pépites envoyées à ceux qui regardent notre caméra (NetFeed, Wire.FRAGS). Identifiant : Fragment.slot (stable, le
## pool se réordonne). D'abord celles parties (Wire.GONE), puis celles qui ont bougé : devant notre caméra (c'est elle
## que voient les autres), les plus proches d'abord ; hors champ, un envoi sur OUT seulement ; enfin quelques
## immobiles en rappel (SWEEP par seconde : rattrape un paquet perdu, sans coût fixe à chaque envoi).

const MOVED := 0.02  ## m : une pépite qui a moins bougé est tenue pour immobile
const SWEEP := 12.0  ## immobiles renvoyées par seconde
const OUT := 4  ## hors champ : un envoi sur OUT
const VIEW := 0.5  ## cosinus du demi-angle « devant la caméra », large : la vue tourne entre deux envois

static var _index := {}  ## matériau -> indice (Wire.materials)

var sent := {}  ## slot -> [position, indice de matériau] envoyés
var _sweep := 0
var _debt := 0.0
var _tick := 0


static func index(m: String) -> int:
	if _index.is_empty():
		var mats := Wire.materials()
		for i in mats.size():
			_index[mats[i]] = i
	return _index.get(m, 0)


## Pépites à envoyer, cap au plus ; dt : temps depuis le dernier envoi.
func pick(w: MineFloor, cap: int, dt: float) -> Array:
	var level := w.level
	if not is_instance_valid(level):
		return []
	_tick += 1
	var eye := level.to_local(w.player.cam.global_position)
	var fwd := (level.to_local(w.player.cam.global_position - w.player.cam.global_basis.z) - eye).normalized()
	var gone := []
	var front := []
	var back := []
	for f in w.pool:
		if f.active:
			var pos := level.to_local(f.global_position)
			var m := index(f.mat)
			var last = sent.get(f.slot)
			if last == null or last[1] != m or (last[0] as Vector3).distance_to(pos) > MOVED:
				var to := pos - eye
				var d2 := to.length_squared()
				var seen := to.dot(fwd) > VIEW * sqrt(d2)
				if seen or _tick % OUT == f.slot % OUT:
					(front if seen else back).append([f.slot, pos, m, d2])
		elif sent.has(f.slot):
			gone.append([f.slot, Vector3.ZERO, Wire.GONE])
	var near := func(a: Array, b: Array) -> bool: return a[3] < b[3]
	front.sort_custom(near)
	back.sort_custom(near)
	var items := gone + front + back
	if items.size() > cap:
		items.resize(cap)
	_debt = minf(_debt + dt * SWEEP, SWEEP)
	var keys := sent.keys()
	if not keys.is_empty() and _debt >= 1.0:
		var have := {}
		for it in items:
			have[it[0]] = true
		while _debt >= 1.0 and items.size() < cap:
			_debt -= 1.0
			_sweep = (_sweep + 1) % keys.size()
			var i: int = keys[_sweep]
			if not have.has(i):
				items.append([i, sent[i][0], sent[i][1]])
	for it in items:
		if it[2] == Wire.GONE:
			sent.erase(it[0])
		else:
			sent[it[0]] = [it[1], it[2]]
	return items
