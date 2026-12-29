class_name Blocks
extends RefCounted
## Grille de blocs d'un étage : données (BlockField) + affichage, coups et casse. Chaque cellule porte la pile que
## dessine la carte des hauteurs de l'étage (Economy.heights : 0 à MAX_H blocs) ; ceux du dessus retombent quand on
## casse le bloc qui les porte. Largage, chutes, pépites écrasées et joueur repoussé : BlockFall. Un bloc est un cube de roche
## entier d'un seul matériau, d'où dépassent ses pépites ; sa roche, qui fonce légèrement avec la rareté du minerai,
## déborde en franges sur ses voisins (blend : RockFringes). Sur un étage de boss, la grille ne sert qu'à l'épreuve « remplissez
## l'ascenseur », aux réglages de l'étage du dessous (spec), sans largage de remplacement.

const MAX_H := 5  # blocs empilés sur une case, au plus (Wire.MAX_STACK)

static var _nub_mat: StandardMaterial3D

var w: MineFloor
var spec := 0  # étage dont la grille suit les réglages (couche du dessus, minerais)
var field: BlockField
var fall: BlockFall
var fringes: RockFringes  # franges de la roche entre voisins
var views := []  # cellule -> Array de StaticBody3D, du sol vers le haut (null une fois détruit)
var hmap: Array  # hauteur de chaque cellule (Economy.heights)
var refill_pending := false
var shadow: MeshInstance3D  # ombre au sol qui annonce la dalle
var veins := Vector3.ZERO  # décalage du bruit des franges (ArtShaders), tiré à chaque dalle
var strikes := 0  # coups de pioche portés (pas ceux de la frappe élargie) : notre hologramme les fait entendre (Pose.strikes)


func _init(world: MineFloor, n: int, spec_floor: int) -> void:
	w = world
	spec = spec_floor
	field = BlockField.new(n)
	views.resize(n * n)
	hmap = Economy.heights(spec)
	fall = BlockFall.new(self)  # un nœud de l'étage : pas de cycle de références avec la grille
	w.level.add_child(fall)
	fringes = RockFringes.new(self)  # de même
	w.level.add_child(fringes)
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
	BlockFall.wake(w, w.level.to_global(cell_center(i)), Vector3(0.75, 0.0, 0.75) * MineFloor.CELL)


## De même au-dessus de toute la grille (effondrée, vidée, rechargée).
func wake_all() -> void:
	var half := (field.size / 2.0 + 0.75) * MineFloor.CELL
	BlockFall.wake(w, w.level.global_position, Vector3(half, 0.0, half))


## Nombre de blocs empilés sur la cellule i à chaque largage.
func layers(i: int) -> int:
	return int(hmap[i])


## L'extracteur du plafond crache la pile de blocs de chacune des cellules données (heights : hauteur imposée de
## certaines piles, sinon layers ; nubs : pépites de chaque bloc, 0 : au hasard ; bonus : une dalle entière peut porter
## un bloc bonus, Bonuses).
func drop(cells: Array, heights := {}, nubs := 0, bonus := true) -> void:
	if cells.is_empty():
		return
	if cells.size() == field.cells.size():
		# Des franges neuves à chaque dalle ; en 64es de mètre, des repères exacts : deux voisins lisent les mêmes colonnes.
		veins = Vector3(w.rng.randi_range(0, 3200), w.rng.randi_range(0, 3200), w.rng.randi_range(0, 3200)) / 64.0
	var star := w.bonuses.choose(self) if bonus and cells.size() == field.cells.size() else Bonuses.NONE
	var bodies := []
	for i in cells:
		field.cells[i] = []
		views[i] = []
		var n: int = heights.get(i, layers(i))
		for s in n:
			var body := _block_body(i, s, n, nubs)
			if star == Vector2i(i, s):
				w.bonuses.place(body)
			field.cells[i].append({"mat": body.get_meta("mat"), "loot": body.get_meta("loot"), "hits": 0})
			views[i].append(body)
			bodies.append(body)
	fall.from_extractor(bodies, cells)  # en chute : leurs franges attendent qu'ils soient posés
	blend()


## Bloc de roche grise, toujours entier, d'un seul matériau : de petits carrés de ce matériau dépassent de ses
## faces (pas dessous, ni dessus quand un bloc l'y recouvre), placés et tournés au hasard. Ce sont exactement les
## pépites qui tomberont, 5 à 9.
func _block_body(i: int, s: int, n: int, nubs := 0) -> StaticBody3D:
	var m := Economy.roll_material(spec, w.rng)
	if GameState.stone_blocks > 0:  # nouvelle partie : les premiers blocs sont de pierre (balance.json : tutorial_stone)
		GameState.stone_blocks -= 1
		m = "stone"
	var vis := model(w, m, [0, 1, 4, 5] if s < n - 1 else [0, 1, 3, 4, 5], nubs)
	var col_shape := CollisionShape3D.new()
	col_shape.shape = w.shape(MineFloor.CELL)
	var body := StaticBody3D.new()
	body.set_meta("cell", i)
	body.set_meta("sub", s)
	body.set_meta("mat", m)
	for key in ["loot", "rock", "shade", "tex"]:
		body.set_meta(key, vis.get_meta(key))
	body.add_child(vis)
	body.add_child(col_shape)
	body.position = cell_center(i) + Vector3.UP * (s + 0.5) * MineFloor.CELL
	w.level.add_child(body)
	return body


## Visuel d'un bloc de matériau m (côté MineFloor.CELL) : cube de roche et pépites qui dépassent des faces données
## (0 à 5 : -x, +x, -y, +y, -z, +z). Métadonnées : « loot » ([matériau, position locale]), « rock » (le cube),
## « shade » (éclat de sa roche), « tex » (numéro de sa texture). Aussi les blocs fixes de FreezeTrial. nubs : nombre
## de pépites (0 : au hasard, block_loot).
static func model(w: MineFloor, m: String, faces: Array, nubs := 0) -> Node3D:
	var size := MineFloor.CELL
	var nub := MineFloor.NUB
	var shade := ArtStyle.rock_shade(m)
	var loot := []  # [matériau, position locale]
	var tilts := []
	var span: Array = Economy.data.block_loot  # pépites par bloc, une de plus à chaque phase
	for t in nubs if nubs > 0 else w.rng.randi_range(int(span[0]), int(span[1])):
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
	# Texture tirée au hasard, par son numéro (RockShader) : la roche ne montre jamais deux fois la même face, et ses
	# voisins la prolongent chez eux (franges, blend) ; le cube reste dans le repère de la grille, celui des franges.
	var tex := w.rng.randi_range(0, RockFringes.TEXTURES - 1)
	base.set_instance_shader_parameter("ident", float(tex))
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
	vis.set_meta("tex", tex)
	return vis


## spread : le coup peut toucher aussi les voisins (frappe élargie, BlockSplash) ; pas ceux qu'elle porte.
func hit(body: Node3D, point: Vector3, spread := true) -> void:
	var i: int = body.get_meta("cell")
	var s: int = body.get_meta("sub")
	var b = field.cells[i][s]
	if b == null:
		return
	w.dust(point, MineFloor.GREY)
	w.sfx.hit(int(b.hits) + 1, point, -6.0 if not spread else 0.0)  # coups 1, 2, 3… dans l'ordre, à chaque bloc
	if spread:
		strikes += 1
	var needed := Economy.hits_needed(b.mat, GameState.pickaxe)
	if spread and (BlockLayer.roll(self, i, s) or BlockColumn.roll(self, i)):  # brise-couche : la couche ; brise-colonne : la colonne
		return
	if spread:
		BlockSplash.spread(self, i, s)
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
	var bonus := body.has_meta("bonus")
	var stars: Array[Transform3D] = []
	if bonus:
		stars = BonusBlock.stars(body)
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
	blend(i)
	if field.is_cell_empty(i):
		_on_cell_emptied(i)
	if bonus:
		w.bonuses.broken(stars)


## Franges de la roche entre voisins (RockFringes) : à refaire dès que la grille change et quand un bloc se pose ;
## around : seulement autour de cette cellule.
func blend(around := -1) -> void:
	fringes.blend(around)


func _on_cell_emptied(i: int) -> void:
	if Economy.is_boss(w.level_floor):
		return
	if w.bonuses.on("pour") and not refill_pending:
		w._after(float(Bonuses.cfg("pour").delay), _pour_cell.bind(i))
		return
	if Economy.data.refill_mode == "cell":
		w._after(Economy.data.cell_delay, _refill_cell.bind(i))
		return
	if field.empty_cells().size() == field.cells.size() and not refill_pending:
		refill_pending = true
		GameState.journal.record("clear")
		var delay: float = Economy.data.slab_delay
		shadow.create_tween().tween_property(shadow.material_override, "albedo_color:a", 0.7, delay)
		w._after(delay, _drop_slab)


func _refill_cell(i: int) -> void:
	if field.is_cell_empty(i) and not refill_pending and not w.trials.intercept():
		drop([i])


## Extracteur ouvert (Bonuses) : les cases vides se remplissent, puis chacune dès qu'elle se vide (_on_cell_emptied).
func pour() -> void:
	if refill_pending:  # la dalle arrive déjà
		return
	var empty := field.empty_cells().filter(func(i: int) -> bool: return layers(i) > 0)
	drop(empty.filter(func(i: int) -> bool: return not w.bonuses.crowded(i)))
	for i in empty.filter(func(i: int) -> bool: return field.is_cell_empty(i)):
		_pour_cell(i)


## Case vidée pendant l'extracteur ouvert : remplie dès que le joueur s'en écarte.
func _pour_cell(i: int) -> void:
	if not w.bonuses.on("pour") or refill_pending or not field.is_cell_empty(i):
		return
	if w.bonuses.crowded(i):
		w._after(0.4, _pour_cell.bind(i))
	else:
		drop([i])


## Juste avant le largage, une épreuve peut commencer : la dalle attend alors sa fin (resume).
func _drop_slab() -> void:
	if w.trials.intercept():
		return
	refill_pending = false
	drop(field.empty_cells())


## Fin d'une épreuve : le largage qu'il a retenu part (une dalle seulement si la grille est vide, sauf refill_mode
## « cell » : chaque case vide).
func resume() -> void:
	refill_pending = false
	var empty := field.empty_cells()
	if Economy.data.refill_mode == "cell" or empty.size() == field.cells.size():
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
	wake_all()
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
## (BlockDamage.crumble : début et fin d'une épreuve). Renvoie le nombre de blocs.
func crumble(within := BlockDamage.CRUMBLE) -> int:
	w.bonuses.lost()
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


## Grille vidée sur-le-champ et dalle larguée (épreuves « remplis l'ascenseur », cibles) ; renvoie le nombre de
## pépites qu'elle porte. heights : seulement ces piles (cellule -> hauteur ; vide : toute la dalle de l'étage) ; nubs :
## pépites de chaque bloc (0 : au hasard).
func reload(heights := {}, nubs := 0) -> int:
	for i in views.size():
		if views[i] is Array:
			for body in views[i]:
				if is_instance_valid(body):
					body.free()
		views[i] = []
		field.cells[i] = []
	wake_all()
	refill_pending = false
	drop(heights.keys() if not heights.is_empty() else range(field.cells.size()), heights, nubs, false)
	var count := 0
	for stack in views:
		for body in stack:
			count += (body.get_meta("loot") as Array).size()
	return count
