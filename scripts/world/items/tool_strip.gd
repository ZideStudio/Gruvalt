class_name ToolStrip
extends Node
## Tout ce que le joueur porte lui est arraché, un objet à la fois dans l'ordre de ses emplacements : sorti de force
## dans la main, il tremble, puis il est arraché et aspiré (en spirale autour de la cible si swirl) jusqu'à la cible,
## détruit au contact (éclats à ses couleurs). Tourbillon du boss du -1 (BossVortex : vers le bloc) ; bouches de la
## cabine au 0, portes grandes ouvertes (SurfaceArrival : vers la plus proche au sol). done : plus rien en main ni en vol.

signal done

const SHAKE := 0.7  # l'objet tremble dans la main (s)
const BETWEEN := 0.5  # entre deux objets (s)
const PULL := 7.0  # vitesse d'aspiration (m/s)

var w: MineFloor
var target: Callable  # -> Vector3 : là où il est avalé (suivi à chaque image)
var reach := 0.5  # détruit à moins de ça de la cible (m)
var swirl := 0.0  # tourbillon autour de la cible (rad/s)
var _flying: Array[Node3D] = []


## Part après delay s ; enfant de parent (libéré avec lui).
static func run(world: MineFloor, parent: Node, to: Callable, near: float, spin := 0.0, delay := 0.0) -> ToolStrip:
	var s := ToolStrip.new()
	s.w = world
	s.target = to
	s.reach = near
	s.swirl = spin
	parent.add_child(s)
	s._strip(delay)
	return s


## Un objet qui n'est pas dans l'inventaire (les lunettes RA) : arraché aussitôt, avant les outils.
func throw(it: Node3D, from: Vector3) -> void:
	w.add_child(it)
	it.global_position = from
	_flying.append(it)
	w.sfx.at("whoosh", from, 0.0, 0.1)


func _strip(delay: float) -> void:
	var p := w.player
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	while not GameState.tool_slots().is_empty() and is_inside_tree():
		var id: String = GameState.tool_slots()[0]
		p.equip_slot(0)
		if p.tool == Player.Tool.NONE:  # il le rangeait : de nouveau en main
			p.equip_slot(0)
		p.shake(0.35, SHAKE)
		w.sfx.at("synth_valve", p.global_position, -8.0, 0.3)
		await get_tree().create_timer(SHAKE, false).timeout
		_tear(id)
		await get_tree().create_timer(BETWEEN, false).timeout
	while not _flying.is_empty() and is_inside_tree():
		await get_tree().process_frame
	done.emit()


## Arraché de la main : il part de la main vers la cible, en culbutant (comme la chute de la crampe).
func _tear(id: String) -> void:
	var p := w.player
	var kind := Player.id_of(Player.tool_of(id))
	p.tool = Player.Tool.NONE
	p.deploy.drop()
	GameState.carry(id, false)
	var it := ToolItem.make(w, kind, GameState.pickaxe)
	it.global_position = p.cam.global_position + p.cam.global_basis * Vector3(0.3, -0.3, -0.6)
	it.freeze = true  # c'est le courant qui le porte
	it.collision_layer = 0
	it.collision_mask = 0
	_flying.append(it)
	w.sfx.at("whoosh", it.global_position, 0.0, 0.1)


func _process(delta: float) -> void:
	if _flying.is_empty():
		return
	var c: Vector3 = target.call()
	for it: Node3D in _flying.duplicate():
		if not is_instance_valid(it):
			_flying.erase(it)
			continue
		var to: Vector3 = c - it.global_position
		if to.length() < reach:
			_shatter(it)
			continue
		var spin := Vector3.UP.cross(to).normalized() * swirl * minf(to.length(), 3.0)
		it.global_position += (to.normalized() * PULL + spin) * delta
		it.rotate(Vector3(1, 0.4, 0.2).normalized(), 9.0 * delta)


## Détruit au contact : éclats à ses couleurs, craquement.
func _shatter(it: Node3D) -> void:
	_flying.erase(it)
	var at := it.global_position
	var tint := Color(0.6, 0.6, 0.62)
	for mi in it.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override
		if m is BaseMaterial3D:
			tint = (m as BaseMaterial3D).albedo_color
			break
	for k in 4:
		w.dust(at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.2, 0.2)), tint)
	w.sfx.at("break", at, 0.0, 0.15)
	it.queue_free()


func _exit_tree() -> void:
	for it in _flying:
		if is_instance_valid(it):
			it.queue_free()
