class_name Items
extends Node3D
## Outils posés dans la salle (ToolItem), nœud de l'étage : ils disparaissent avec lui. Un outil acheté qu'on n'a ni
## sur soi, ni ici, ni en route (livraison, forge) est perdu : il tombe de l'extracteur au prochain largage de blocs,
## après eux, trappes restées ouvertes (return_delay), et rebondit hors du carré des croix ; sans largage en vue,
## l'extracteur le rend seul return_wait s après sa perte.
## Forge (GameState.forge_stage) : à la sortie du terminal, l'ancienne pioche vole jusqu'à la bouche du stockage, qui
## reçoit les pépites qu'elle avait coûtées, puis la nouvelle sort de la livraison. Ni au 0, ni chez les voisins.

const STAGGER := 0.3  # écart entre deux outils rendus d'un même largage (s)
const TICK := 0.25  # écart entre deux recherches d'outil perdu (s)

var w: MineFloor
var cross := 0.0  # demi-côté du carré des croix au sol : un outil rendu rebondit jusqu'à en sortir
var _wait := 0.0  # depuis le dernier largage, avec un outil perdu (s)
var _check := 0.0


static func build(world: MineFloor, marks: int) -> Items:
	var it := Items.new()
	it.w = world
	it.cross = marks * MineFloor.CELL / 2.0 + FloorLights.MARGIN
	world.level.add_child(it)
	return it


func _ready() -> void:
	_resume.call_deferred()  # après la borne


## Forge interrompue (partie rechargée, étage changé) : l'ancienne pioche est rendue d'office, la nouvelle livrée.
func _resume() -> void:
	if GameState.forge_stage == 1:
		_refund()
	elif GameState.forge_stage == 2 and is_instance_valid(w.dispenser):
		w.dispenser.deliver("pickaxe")


static func cfg() -> Dictionary:
	return Economy.data.items


## Outils perdus : achetés, ni sur soi, ni dans la salle, ni en route.
func lost() -> Array:
	return GameState.TOOLS.filter(func(t): return GameState.owns(t) and not t in GameState.carried and not here(t) \
		and not (t == "pickaxe" and GameState.forge_stage > 0))


## Outil de type t dans la salle (au sol, en l'air, attendu dans l'extracteur) ou dans la file de la livraison.
func here(t: String) -> bool:
	return find(t) != null or (is_instance_valid(w.dispenser) and w.dispenser.carries(t))


func find(t: String) -> ToolItem:
	for c in get_children():
		if c is ToolItem and c.kind == t and not c.gone:
			return c
	return null


## Largage de blocs (BlockFall) : les outils perdus suivent les blocs. Rend le temps à ajouter aux trappes ouvertes.
func follow() -> float:
	_wait = 0.0
	var out := lost()
	if out.is_empty():
		return 0.0
	var delay := float(cfg().return_delay)
	_drop(out, Extractor.OPEN + delay)
	return delay + STAGGER * (out.size() - 1)


## Les outils kinds tombent du caisson de l'extracteur, le premier après delay s : cachés dedans d'ici là.
func _drop(kinds: Array, delay: float) -> void:
	var ex := w.extractor
	for k in kinds.size():
		var it := ToolItem.make(w, kinds[k], GameState.pickaxe)
		it.global_position = ex.to_global(Vector3(w.rng.randf_range(-0.3, 0.3), 0.4, w.rng.randf_range(-0.3, 0.3)))
		it.freeze = true
		it.visible = false
		it.collision_layer = 0
		w._after(delay + k * STAGGER, func():
			if not is_instance_valid(it):
				return
			it.visible = true
			it.freeze = false
			it.collision_layer = ToolItem.LAYER
			it.linear_velocity = Vector3(w.rng.randf_range(-1, 1), -1.0, w.rng.randf_range(-1, 1))
			it.angular_velocity = Vector3(w.rng.randf_range(-4, 4), w.rng.randf_range(-4, 4), w.rng.randf_range(-4, 4))
			it.global_position.y -= 0.6
			it.bounce_out(cross)
			ex.burst())


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = TICK
	if not is_instance_valid(w.extractor) or lost().is_empty() or _later():
		_wait = 0.0
		return
	_wait += TICK
	if _wait >= float(cfg().return_wait):  # aucun largage de blocs : l'extracteur le rend seul
		w.extractor.spit(follow())


## Un largage de blocs s'annonce (dalle attendue, salle encore éteinte) : les outils perdus le suivront. Ou
## l'extracteur est pris : boss, épreuve.
func _later() -> bool:
	if Economy.is_boss(w.level_floor) and not GameState.boss_beaten(w.level_floor) or w.events.current != null:
		return true
	return (is_instance_valid(w.blocks) and w.blocks.refill_pending) or w.level.get_children().any(func(c): return c is Arrival)


## Skin porté changé (Cosmetics) : les outils posés le prennent aussi.
func reskin() -> void:
	for it in get_children():
		if it is ToolItem and not it.gone:
			it.reskin()


## Sortie du terminal après une forge : l'ancienne pioche quitte la main (ou le sol) et vole jusqu'au stockage.
func forge_return() -> void:
	if GameState.forge_stage != 1:
		return
	var p := w.player
	var it := find("pickaxe")
	if "pickaxe" in GameState.carried:
		GameState.carry("pickaxe", false)
		if p.tool == Player.Tool.PICKAXE:
			p.empty_hands()
		it = ToolItem.make(w, "pickaxe", GameState.pickaxe - 1)
		it.global_position = p.pick.global_position
	if it == null or not is_instance_valid(w.storage):
		_refund()
		return
	w.sfx.at("whoosh", it.global_position, -10.0, 0.1)
	var path := w.storage.throat(w.storage.mouth_point(), true)
	var front: Vector3 = path[0] + w.storage.global_basis.z.normalized() * 0.5  # devant la bouche : il y est happé
	it.fly_to(front, path, float(cfg().forge_fly), _refund)


## L'ancienne pioche est rendue : ses pépites au stockage, la nouvelle à la livraison.
func _refund() -> void:
	if GameState.forge_stage != 1:
		return
	GameState.carry("pickaxe", false)
	if w.player.tool == Player.Tool.PICKAXE:
		w.player.empty_hands()
	var old := Economy.pickaxe(GameState.pickaxe - 1)
	var frags: Dictionary = old.get("cost_fragments", {})
	for m in frags:
		for k in int(frags[m]):
			GameState.deposit(m, Economy.fragment_value(m, GameState.max_floor))
	GameState.forge_stage = 2
	GameState.save_game()
	if is_instance_valid(w.dispenser):
		w.dispenser.deliver("pickaxe")


## Un bloc tombe : les outils dessous sont projetés vers les murs, comme les pépites (BlockFall.crush).
func crush(g: Vector3, half: Vector3, fresh: Array, fling: Callable) -> void:
	for c in get_children():
		var it := c as ToolItem
		if it == null or it.gone or it.freeze:
			continue
		var d := it.global_position - g
		if absf(d.x) < half.x + 0.2 and absf(d.y) < half.y + 0.2 and absf(d.z) < half.z + 0.2:
			it.fling(fling.call(it.global_position), fresh)
