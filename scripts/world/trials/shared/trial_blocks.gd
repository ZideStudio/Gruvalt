class_name TrialBlocks
extends RefCounted
## Blocs posés par une épreuve (infiltration, inondation) : un bloc de la grille (minerai tiré aux réglages de l'étage,
## Blocks.model), un peu de travers, avec sa collision. Cassable en hits coups de pioche quelle que soit la pioche
## (on_hit, paliers de BlockDamage), puis il s'effondre ; les autres s'effondrent ensemble à la fin (BlockDamage.crumble).

const FACES := [0, 1, 3, 4, 5]  # pépites sur les côtés et le dessus


## Bloc posé au sol en p (coordonnées de parent) ; hits > 0 : cassable, on_break(corps) une fois cassé ; ore : son minerai
## (sinon tiré aux réglages de l'étage) ; straight : droit et pile en p (empilé, Reproduisez le cube), sinon un peu de
## travers. manual : la frappe continue (PickAuto) ne le vise pas, chaque coup est voulu.
static func make(w: MineFloor, parent: Node3D, p: Vector3, hits := 0, on_break := Callable(), ore := "",
		straight := false, manual := false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = p + Vector3.UP * MineFloor.CELL / 2.0
	if not straight:
		body.position += Vector3(w.rng.randf_range(-0.06, 0.06), 0.0, w.rng.randf_range(-0.06, 0.06))
		body.rotation.y = w.rng.randf_range(-0.08, 0.08)
	if manual:
		body.set_meta("manual", true)
	var vis := Blocks.model(w, ore if not ore.is_empty() else Economy.roll_material(w.blocks.spec, w.rng), FACES)
	body.set_meta("shade", vis.get_meta("shade"))  # éclat des débris quand il s'effondre
	body.add_child(vis)
	var col := CollisionShape3D.new()
	col.shape = w.shape(MineFloor.CELL)
	body.add_child(col)
	parent.add_child(body)
	if hits > 0:
		arm(w, body, hits, on_break)
	return body


## Le bloc devient cassable en hits coups, puis on_break(corps) : à sa création, ou plus tard (blocs du boss).
static func arm(w: MineFloor, body: StaticBody3D, hits: int, on_break := Callable()) -> void:
	body.set_meta("hits", 0)
	body.set_meta("on_hit", _hit.bind(w, body, hits, on_break))


static func _hit(at: Vector3, w: MineFloor, body: StaticBody3D, need: int, on_break: Callable) -> void:
	if not is_instance_valid(body) or not body.has_meta("on_hit"):
		return
	var n: int = body.get_meta("hits") + 1
	body.set_meta("hits", n)
	w.sfx.hit(n, at)
	if n < need:
		BlockDamage.show(w, body, BlockDamage.stage(n, need))
		return
	body.remove_meta("on_hit")
	BlockDamage.crumble(w, [body], 0.0)
	if on_break.is_valid():
		on_break.call(body)
