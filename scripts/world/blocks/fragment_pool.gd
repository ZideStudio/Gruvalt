class_name FragmentPool
extends RefCounted
## Pépites de la salle (MineFloor.pool : toutes celles créées, pool[slot] ; libres dans free_slots). Sortie plafonnée
## (fragment_cap) : au plafond, la plus ancienne (file des sorties, _queue) disparaît et lui laisse sa place, en
## poussière si le joueur est assez près pour la voir. Recherches par requête physique : seules les pépites proches
## sont parcourues (des milliers au sol en phase 3). Chutes hors du monde vérifiées par tranches.

const FALL_SCAN := 256  # pépites vérifiées par frame physique (chutes hors du monde)
const SEEN := 12.0  # plus près du joueur, la pépite qui disparaît part en poussière (m)

var w: MineFloor
var _fall_at := 0
var _queue: Array[Fragment] = []  # sorties, de la plus ancienne à la plus récente (entrées périmées comprises)
var _ids := PackedInt64Array()  # numéro de sortie de chaque entrée : périmée s'il n'est plus celui de la pépite
var _head := 0  # première entrée encore à lire
var _serial := 0
var _dusted := 0  # frame physique de la dernière poussière : une seule par frame
var _query := PhysicsShapeQueryParameters3D.new()
var _sphere := SphereShape3D.new()
var _box := BoxShape3D.new()


func _init(world: MineFloor) -> void:
	w = world
	_query.collision_mask = Fragment.LAYER
	_query.collide_with_areas = false


## n : pépites fusionnées en elle (aspistolet), de valeur totale value.
func spawn(m: String, value: float, pos: Vector3, vel: Vector3, n := 1) -> Fragment:
	var f: Fragment = null
	if Fragment.live >= Economy.fragment_cap():
		f = _oldest()
		if f == null:
			return null
		var frame := Engine.get_physics_frames()
		if frame != _dusted and f.global_position.distance_to(w.player.global_position) < SEEN:
			_dusted = frame
			w.dust(f.global_position, Economy.color(f.mat))
		f.deactivate()
		if not w.free_slots.is_empty() and w.free_slots.back() == f:
			w.free_slots.pop_back()  # elle vient d'y entrer : reprise aussitôt
	while f == null and not w.free_slots.is_empty():
		var c: Fragment = w.free_slots.pop_back()
		if not c.active:  # une reprise depuis sa sortie y laisse une entrée périmée
			f = c
	if f == null:  # sous le plafond, aucune libre : le pool ne dépasse jamais fragment_cap
		f = Fragment.new()
		f.slot = w.pool.size()
		f.home = w
		w.pool.append(f)
		w.add_child(f)
	f.activate(m, value, w.material(Economy.color(m)), pos, vel)
	_serial += 1
	f.serial = _serial
	_queue.append(f)
	_ids.append(_serial)
	if _queue.size() - _head > 2 * Economy.fragment_cap() + 1024:  # sous le plafond, rien ne la lit : elle se tasse
		_compact()
	if n > 1:
		f.count = n
		f.mesh.scale = Vector3.ONE * Fragment.grown(n)
	return f


## Pépites actives dans la sphère, de la plus proche à la plus lointaine (au plus most, prises au hasard au-delà).
func near(pos: Vector3, radius: float, most := 512) -> Array:
	var out := []
	for f in in_sphere(pos, radius, most):
		out.append([f.global_position.distance_squared_to(pos), f])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(e): return e[1])


func in_sphere(pos: Vector3, radius: float, most := 512) -> Array[Fragment]:
	_sphere.radius = maxf(radius, 0.01)
	return _shape(_sphere, Transform3D(Basis(), pos), most)


## Pépites actives dans la boîte (centre, demi-tailles, orientation ; globales).
func in_box(center: Vector3, half: Vector3, basis := Basis(), most := 512) -> Array[Fragment]:
	_box.size = (half * 2.0).max(Vector3.ONE * 0.01)
	return _shape(_box, Transform3D(basis, center), most)


func _shape(shape: Shape3D, xf: Transform3D, most: int) -> Array[Fragment]:
	var out: Array[Fragment] = []
	if not w.is_inside_tree():
		return out
	_query.shape = shape
	_query.transform = xf
	for hit in w.get_world_3d().direct_space_state.intersect_shape(_query, most):
		var f := hit.collider as Fragment
		if f and f.active:
			out.append(f)
	return out


## Plafond atteint : la plus ancienne pépite encore en jeu (hors des mains : remise en fin de file), null s'il n'y en a
## pas. File lue de la tête, entrées périmées sautées (rendue au pool, puis ressortie : nouveau numéro).
func _compact() -> void:
	var q: Array[Fragment] = []
	var ids := PackedInt64Array()
	for k in range(_head, _queue.size()):
		if _queue[k].active and _queue[k].serial == _ids[k]:
			q.append(_queue[k])
			ids.append(_ids[k])
	_queue = q
	_ids = ids
	_head = 0


func _oldest() -> Fragment:
	var held := 0  # tenues, déjà remises en fin de file : au-delà, il n'y a plus qu'elles
	while _head < _queue.size():
		var f := _queue[_head]
		var id := _ids[_head]
		_head += 1
		if _head > 4096 and _head * 2 > _queue.size():  # tête lue : la file se tasse
			_queue = _queue.slice(_head)
			_ids = _ids.slice(_head)
			_head = 0
		if not f.active or f.serial != id:
			continue
		if f in w.player.held:
			_queue.append(f)
			_ids.append(id)
			held += 1
			if held > w.player.held.size():
				return null
			continue
		return f
	return null


## À chaque frame physique : FALL_SCAN pépites vérifiées ; tombées hors du monde, rendues au pool.
func check_falls() -> void:
	var n := w.pool.size()
	for k in mini(FALL_SCAN, n):
		_fall_at = (_fall_at + 1) % n
		var f := w.pool[_fall_at]
		if f.active and f.global_position.y < -5.0:
			f.deactivate()


## Plafond abaissé (graphismes) : les pépites en trop, les plus anciennes d'abord, partent en poussière.
func trim() -> void:
	var cap := Economy.fragment_cap()
	if Fragment.live <= cap:
		return
	var live := w.pool.filter(func(f: Fragment) -> bool: return f.active and not f in w.player.held)
	live.sort_custom(func(a, b): return a.born < b.born)
	for f in live:
		if Fragment.live <= cap:
			return
		w.dust(f.global_position, Economy.color(f.mat))
		f.deactivate()
