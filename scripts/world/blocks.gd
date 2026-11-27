class_name Blocks
extends RefCounted
## Grille de blocs d'un étage : données (BlockField) + affichage, coups et casse. Chaque cellule porte un bloc, plus
## un second par-dessus sur les cellules « top » de l'étage (balance.json), et un troisième sur les « high » ; ceux du
## dessus retombent quand on casse le bloc qui les porte. Largage, chutes, pépites écrasées et joueur repoussé : BlockFall. Un bloc est un cube de roche
## entier d'un seul matériau, d'où dépassent ses pépites ; sa roche, d'autant plus sombre que le minerai est rare,
## déborde en franges sur ses voisins (blend). Sur un étage de boss, la grille ne sert qu'à l'événement « remplissez
## l'ascenseur », aux réglages de l'étage du dessous (spec), sans largage de remplacement.

const FADE := 0.3  # fondu des franges quand un voisin arrive, casse ou retombe (s)

static var _nub_mat: StandardMaterial3D

var w: MineFloor
var spec := 0  # étage dont la grille suit les réglages (couche du dessus, minerais)
var field: BlockField
var fall: BlockFall
var views := []  # cellule -> Array de StaticBody3D, du sol vers le haut (null une fois détruit)
var top: Array  # cellules à deux blocs
var high: Array  # cellules à trois blocs
var refill_pending := false
var shadow: MeshInstance3D  # ombre au sol qui annonce la dalle
var veins := Vector3.ZERO  # décalage du bruit des franges (ArtShaders), tiré à chaque dalle


func _init(world: MineFloor, n: int, spec_floor: int) -> void:
	w = world
	spec = spec_floor
	field = BlockField.new(n)
	views.resize(n * n)
	top = Economy.top_cells(spec)
	high = Economy.high_cells(spec)
	fall = BlockFall.new(self)  # un nœud de l'étage : pas de cycle de références avec la grille
	w.level.add_child(fall)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * n * MineFloor.CELL
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0, 0, 0, 0)
	shadow = MeshInstance3D.new()
	shadow.mesh = plane
	shadow.material_override = sm
	shadow.position.y = 0.01
	w.level.add_child(shadow)


## Centre d'une cellule au sol, en coordonnées de l'étage.
func cell_center(i: int) -> Vector3:
	var n := field.size
	return Vector3((i % n - (n - 1) / 2.0) * MineFloor.CELL, 0.0, (floori(float(i) / n) - (n - 1) / 2.0) * MineFloor.CELL)


## Pépites endormies au-dessus de la cellule i (le moteur ne les réveille pas quand leur appui disparaît) : sans
## cela, elles restent en l'air sur un bloc cassé ou sur celui qui retombe.
func wake(i: int) -> void:
	var c := w.level.to_global(cell_center(i))
	var half := MineFloor.CELL * 0.75
	for f in w.pool:
		if f.active and f.sleeping and absf(f.global_position.x - c.x) < half and absf(f.global_position.z - c.z) < half:
			f.sleeping = false


## Nombre de blocs empilés sur la cellule i à chaque largage.
func layers(i: int) -> int:
	return 1 + int(i in top) + int(i in top and i in high)


## L'extracteur du plafond crache la pile de blocs de chacune des cellules données (heights : hauteur imposée de
## certaines piles, sinon layers).
func drop(cells: Array, heights := {}) -> void:
	if cells.is_empty():
		return
	if cells.size() == field.cells.size():
		veins = Vector3(w.rng.randf(), w.rng.randf(), w.rng.randf()) * 50.0  # des franges neuves à chaque dalle
	var bodies := []
	for i in cells:
		field.cells[i] = []
		views[i] = []
		var n: int = heights.get(i, layers(i))
		for s in n:
			var body := _block_body(i, s, n)
			var loot: Array = body.get_meta("loot")
			field.cells[i].append({"mat": loot[0][0], "loot": loot, "hits": 0})
			views[i].append(body)
			bodies.append(body)
	blend()
	fall.from_extractor(bodies, cells)


## Bloc de roche grise, toujours entier, d'un seul matériau : de petits carrés de ce matériau dépassent de ses
## faces (pas dessous, ni dessus quand un bloc l'y recouvre), placés et tournés au hasard. Ce sont exactement les
## pépites qui tomberont, 5 à 9.
func _block_body(i: int, s: int, n: int) -> StaticBody3D:
	var m := Economy.roll_material(spec, w.rng)
	if GameState.stone_blocks > 0:  # nouvelle partie : les premiers blocs sont de pierre (balance.json : tutorial_stone)
		GameState.stone_blocks -= 1
		m = "stone"
	var vis := model(w, m, [0, 1, 4, 5] if s < n - 1 else [0, 1, 3, 4, 5])
	var col_shape := CollisionShape3D.new()
	col_shape.shape = w.shape(MineFloor.CELL)
	var body := StaticBody3D.new()
	body.set_meta("cell", i)
	body.set_meta("sub", s)
	for key in ["loot", "rock", "shade"]:
		body.set_meta(key, vis.get_meta(key))
	body.add_child(vis)
	body.add_child(col_shape)
	body.position = cell_center(i) + Vector3.UP * (s + 0.5) * MineFloor.CELL
	w.level.add_child(body)
	return body


## Visuel d'un bloc de matériau m (côté MineFloor.CELL) : cube de roche et pépites qui dépassent des faces données
## (0 à 5 : -x, +x, -y, +y, -z, +z). Métadonnées : « loot » ([matériau, position locale]), « rock » (le cube),
## « shade » (éclat de sa roche). Aussi les blocs fixes de FreezeEvent.
static func model(w: MineFloor, m: String, faces: Array) -> Node3D:
	var size := MineFloor.CELL
	var nub := MineFloor.NUB
	var shade := ArtStyle.rock_shade(m)
	var loot := []  # [matériau, position locale]
	var tilts := []
	for t in w.rng.randi_range(5, 9):
		var face: int = faces.pick_random()
		var axis := floori(face / 2.0)
		var pos := Vector3.ZERO
		pos[axis] = (size / 2 - w.rng.randf() * nub * 0.4) * (1.0 if face % 2 == 1 else -1.0)
		pos[(axis + 1) % 3] = w.rng.randf_range(-0.5, 0.5) * size
		pos[(axis + 2) % 3] = w.rng.randf_range(-0.5, 0.5) * size
		loot.append([m, pos])
		tilts.append(Basis.from_euler(Vector3(w.rng.randf(), w.rng.randf(), w.rng.randf()) * TAU))
	var vis := Node3D.new()  # tout le visuel, pour l'effet d'impact
	var base := MeshInstance3D.new()
	base.mesh = w.cube(size)
	base.material_override = w.surface("rock", MineFloor.GREY)
	# Texture décalée au hasard : la roche ne montre jamais deux fois la même face ; le cube reste dans le repère de
	# la grille, celui des franges (blend).
	base.set_instance_shader_parameter("seed", Vector3(w.rng.randf(), w.rng.randf(), w.rng.randf()) * 50.0)
	base.set_instance_shader_parameter("tone", shade)
	vis.add_child(base)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = w.cube(nub)
	mm.instance_count = loot.size()
	for k in loot.size():
		mm.set_instance_transform(k, Transform3D(tilts[k], loot[k][1]))
		mm.set_instance_color(k, Economy.color(loot[k][0]))
	if _nub_mat == null:
		_nub_mat = StandardMaterial3D.new()
		# Même rendu que la pépite libre (Look.material) : couleur en sRGB, ombrage toon.
		_nub_mat.vertex_color_use_as_albedo = true
		_nub_mat.vertex_color_is_srgb = true
		CelShading.toon(_nub_mat)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _nub_mat
	vis.add_child(mmi)
	vis.set_meta("loot", loot)
	vis.set_meta("rock", base)
	vis.set_meta("shade", shade)
	return vis


func hit(body: Node3D, point: Vector3) -> void:
	var i: int = body.get_meta("cell")
	var s: int = body.get_meta("sub")
	var b = field.cells[i][s]
	if b == null:
		return
	w.dust(point, MineFloor.GREY)
	w.sfx.hit(int(b.hits) + 1, point)  # coups 1, 2, 3… dans l'ordre, à chaque bloc
	var needed := Economy.hits_needed(b.mat, GameState.pickaxe)
	if field.hit(i, s, needed):
		_break(i, s, body, b.loot)
		return
	BlockDamage.show(w, body, BlockDamage.stage(b.hits, needed))
	var vis: Node3D = body.get_child(0)
	vis.scale = Vector3.ONE * 0.92
	vis.create_tween().tween_property(vis, "scale", Vector3.ONE, 0.12)


## Chaque carré de butin devient un fragment, éjecté depuis sa place sur le bloc ; le bloc du dessus, s'il y en a
## un, retombe à sa place.
func _break(i: int, s: int, body: Node3D, loot: Array) -> void:
	views[i][s] = null
	for n in loot:
		var m: String = n[0]
		GameState.journal.find("ore:" + m)
		var pos := body.to_global(n[1])
		var vel := (pos - body.global_position).normalized() * 2.0 + Vector3.UP * 2.0
		w.spawn_fragment(m, Economy.fragment_value(m, spec), pos, vel)
	BlockDamage.shatter(w, body)
	w.sfx.at("break", body.global_position, -9.0, 0.08)
	body.free()
	wake(i)
	GameState.happened.emit("break")
	GameState.journal.count_block(GameState.phase, GameState.floor_num)
	GameState.journal.record("break", loot[0][0] if not loot.is_empty() else "")
	w.player.shake(0.2)
	if field.settle(i, s):
		for k in range(s, views[i].size() - 1):
			var above: Node3D = views[i][k + 1]
			views[i][k] = above
			if above:
				above.set_meta("sub", k)
				fall.settle(i, above)
		views[i][views[i].size() - 1] = null
	blend()
	if field.is_cell_empty(i):
		_on_cell_emptied(i)


## Éclat de chaque bloc (rareté de son minerai) qui déborde sur ses voisins, le sombre sur le clair et le clair sur
## le sombre (ArtShaders, VEINS). À refaire dès que la grille change ; un bloc déjà posé y passe en fondu.
func blend() -> void:
	var n := field.size
	for i in views.size():
		if views[i] is not Array:
			continue
		for s in views[i].size():
			var body: Node3D = views[i][s]
			if body == null:
				continue
			var x := i % n
			# Voisins des côtés +x, +y, +z, puis -x, -y, -z.
			var near := [_at(i + 1, s) if x < n - 1 else null, _at(i, s + 1), _at(i + n, s),
				_at(i - 1, s) if x > 0 else null, _at(i, s - 1), _at(i - n, s)]
			var own: float = body.get_meta("shade")
			var up := Vector3.ZERO
			var down := Vector3.ZERO
			for k in 3:
				up[k] = near[k].get_meta("shade") - own if near[k] else 0.0
				down[k] = near[k + 3].get_meta("shade") - own if near[k + 3] else 0.0
			var rock: MeshInstance3D = body.get_meta("rock")
			rock.set_instance_shader_parameter("anchor", cell_center(i) + Vector3.UP * (s + 0.5) * MineFloor.CELL + veins)
			_fade(rock, up, down)


## Bloc encore debout dans la cellule i, couche s (null hors de la grille ou s'il n'y en a pas).
func _at(i: int, s: int) -> Node3D:
	if i < 0 or i >= views.size() or views[i] is not Array or s < 0 or s >= views[i].size():
		return null
	return views[i][s]


## Franges d'un bloc vers ses voisins (écarts d'éclat, côtés + et -) : d'emblée pour un bloc neuf, en fondu sinon.
func _fade(rock: MeshInstance3D, up: Vector3, down: Vector3) -> void:
	var from: Array = rock.get_meta("bleed", [up, down])
	var step := func(k: float) -> void:
		var now := [from[0].lerp(up, k), from[1].lerp(down, k)]
		rock.set_meta("bleed", now)
		rock.set_instance_shader_parameter("bleed_pos", now[0])
		rock.set_instance_shader_parameter("bleed_neg", now[1])
	if rock.has_meta("fade"):
		(rock.get_meta("fade") as Tween).kill()
	if from[0] == up and from[1] == down:
		step.call(1.0)
		return
	var t := rock.create_tween()
	t.tween_method(step, 0.0, 1.0, FADE)
	rock.set_meta("fade", t)


func _on_cell_emptied(i: int) -> void:
	if Economy.is_boss(w.level_floor):
		return
	if Economy.data.refill_mode == "cell":
		w._after(Economy.data.cell_delay, _refill_cell.bind(i))
		return
	if GameState.level("extractor") > 0:  # extracteur amélioré : il recharge aussi chaque case vidée, à son rythme
		w._after(GameState.value("extractor"), _refill_cell.bind(i))
	if field.empty_cells().size() == field.cells.size() and not refill_pending:
		refill_pending = true
		GameState.journal.record("clear")
		var delay: float = Economy.data.slab_delay
		shadow.create_tween().tween_property(shadow.material_override, "albedo_color:a", 0.7, delay)
		w._after(delay, _drop_slab)


func _refill_cell(i: int) -> void:
	if field.is_cell_empty(i) and not refill_pending and not w.events.intercept():
		drop([i])


## Juste avant le largage, un événement peut commencer : la dalle attend alors sa fin (resume).
func _drop_slab() -> void:
	if w.events.intercept():
		return
	refill_pending = false
	drop(field.empty_cells())


## Fin d'un événement : le largage qu'il a retenu part (une dalle seulement si la grille est vide, sauf extracteur :
## chaque case vide, dont celles qu'une dalle limitée a laissées).
func resume() -> void:
	refill_pending = false
	var empty := field.empty_cells()
	if Economy.data.refill_mode == "cell" or GameState.level("extractor") > 0 or empty.size() == field.cells.size():
		drop(empty)


## Grille vidée sur-le-champ, en poussière (le bloc du boss réapparaît par-dessus).
func clear() -> void:
	for i in views.size():
		if views[i] is Array:
			for body in views[i]:
				if is_instance_valid(body):
					w.dust(body.global_position, MineFloor.GREY)
					body.free()
		views[i] = []
		field.cells[i] = []
	refill_pending = false
	var sm: StandardMaterial3D = shadow.material_override
	sm.albedo_color.a = 0.0


## Visuel d'un bloc (model) repeint au matériau m : éclat de la roche, couleur des pépites (RainCeiling réutilise ses
## blocs d'une chute à l'autre).
static func paint(vis: Node3D, m: String) -> void:
	var shade := ArtStyle.rock_shade(m)
	(vis.get_meta("rock") as MeshInstance3D).set_instance_shader_parameter("tone", shade)
	vis.set_meta("shade", shade)
	for mmi: MultiMeshInstance3D in vis.find_children("*", "MultiMeshInstance3D", false, false):
		for k in mmi.multimesh.instance_count:
			mmi.multimesh.set_instance_color(k, Economy.color(m))


## Grille vidée tout de suite pour le jeu, ses blocs s'effondrant l'un après l'autre en moins de within secondes
## (BlockDamage.crumble : début et fin d'un événement). Renvoie le nombre de blocs.
func crumble(within := BlockDamage.CRUMBLE) -> int:
	var bodies := []
	for i in views.size():
		if views[i] is Array:
			for body in views[i]:
				if is_instance_valid(body):
					bodies.append(body)
		views[i] = []
		field.cells[i] = []
	refill_pending = false
	var sm: StandardMaterial3D = shadow.material_override
	sm.albedo_color.a = 0.0
	BlockDamage.crumble(w, bodies, within)
	return bodies.size()


## Grille vidée sur-le-champ et dalle larguée (événements « remplis l'ascenseur », cibles) ; renvoie le nombre de
## pépites qu'elle porte. Au plus cap blocs (0 : toute la dalle) : des cases au hasard, la couche du bas d'abord.
func reload(cap := 0) -> int:
	for i in views.size():
		if views[i] is Array:
			for body in views[i]:
				if is_instance_valid(body):
					body.free()
		views[i] = []
		field.cells[i] = []
	refill_pending = false
	var heights := _heights(cap)
	drop(heights.keys() if not heights.is_empty() else range(field.cells.size()), heights)
	var count := 0
	for stack in views:
		for body in stack:
			count += (body.get_meta("loot") as Array).size()
	return count


## Hauteur des piles d'une dalle d'au plus cap blocs, couche par couche, cases au hasard ; vide si elle tient entière.
func _heights(cap: int) -> Dictionary:
	var cells := range(field.cells.size())
	var total := 0
	for i in cells:
		total += layers(i)
	if cap <= 0 or total <= cap:
		return {}
	cells.shuffle()
	var heights := {}
	for s in 3:
		for i in cells:
			if layers(i) > s and cap > 0:
				heights[i] = s + 1
				cap -= 1
	return heights
