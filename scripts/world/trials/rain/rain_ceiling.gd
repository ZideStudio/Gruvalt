class_name RainCeiling
extends Node3D
## Plafond de la pluie de blocs (RainTrial) : de petits extracteurs jointifs le couvrent d'un mur à l'autre, une case
## d'environ TILE mètres chacun, sa zone de chute pile en dessous. Caissons, trappes, zones et cônes en MultiMesh
## (quelques passes de dessin pour toute la salle) ; seules les cases actives bougent ou s'allument, les autres ont
## une transformation nulle. Annoncée (warn), une zone s'allume au sol (bandes de danger, ArtShaders.HAZARD) : ce sont
## les dalles qui luisent ; les trappes s'ouvrent et un vrai bloc (roche et pépites d'un minerai de l'étage,
## Blocks.model, à la taille de la case) tombe pendant l'annonce, pour toucher le sol (ou le meuble dessous) à sa fin
## exacte : la zone s'éteint à l'impact, le bloc éclate en poussière. Lui bouche la lumière rouge du caisson : le
## faisceau (ArtShaders.CONE) s'arrête sur son dessus et s'allonge avec sa chute, jamais au travers ni en dessous. Plus l'annonce est
## courte, plus la chute est rapide.

const TILE := 3.0  # côté visé d'une case (m), ajusté pour couvrir la salle exactement
const DEPTH := 0.9  # hauteur d'un caisson sous le plafond
const GAP := 0.14  # jour entre deux caissons
const BLOCK := 0.85  # côté du bloc, en part de la case
const OPEN := 0.3  # ouverture des trappes : le bloc part à ce moment (s, au plus)
const FALL := 0.8  # chute du bloc jusqu'au sol (s, au plus)
const DROP_SHARE := 0.75  # part de l'annonce que prennent au plus l'ouverture et la chute (annonce courte : chute rapide)
const FACES := [0, 1, 2, 3, 4, 5]  # pépites sur toutes les faces : il tombe, on le voit de dessous
const SHUT := 0.4  # fermeture des trappes, une fois le bloc posé (s)
const SWING := 1.6  # trappes ouvertes (rad)
const PULSE := 9.0  # pulsation de l'annonce (rad/s)
const RED := Color(1.0, 0.08, 0.04)
const NEAR := 12.0  # poussière et bruit seulement à cette distance du joueur (m)
const MOUTH := MineFloor.HEIGHT - DEPTH  # bas des caissons

enum State { IDLE, WARN, FALL, SHUT }

signal placed(k: int, block: Node3D)  ## mode keep : bloc posé, laissé à l'épreuve (inondation)

static var _hazard: Shader
static var _cone: Shader

var w: MineFloor
var count := 1  # cases par côté
var tile := TILE
var size := 1.0  # côté d'un bloc (m)
var cells := []  # {pos (centre au sol), land (hauteur d'arrivée), base (sol de la case), state, t, warn, open, fall, block, spot, size}
var keep := false  # inondation : des dalles de 2 × 2 blocs d'un mètre, qui restent où elles se posent (placed)
var surface := -INF  # inondation : hauteur de l'eau ; une zone annoncée reste au-dessus, visible
var _mark_size := 1.0  # côté d'une zone (m)
var _flaps: MultiMesh
var _marks: MultiMesh
var _cones: MultiMesh
var _pool: Array[Node3D] = []  # blocs au repos
var _zero := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)


func setup(world: MineFloor, r: float) -> void:
	w = world
	count = maxi(roundi(r * 2.0 / TILE), 1)
	tile = r * 2.0 / count
	size = tile * BLOCK
	var space := get_world_3d().direct_space_state
	for i in count:
		for j in count:
			var p := Vector3(-r + (i + 0.5) * tile, 0, -r + (j + 0.5) * tile)
			var q := PhysicsRayQueryParameters3D.create(to_global(p + Vector3.UP * 7.5), to_global(p), 1)
			var hit := space.intersect_ray(q)
			var land := to_local(hit.position).y if hit else 0.0
			cells.append({"pos": p, "land": land, "base": land, "state": State.IDLE, "t": 0.0, "warn": 1.0, "open": OPEN,
				"fall": FALL, "block": null, "spot": p, "size": size})
	_build()


## Cases par côté du plafond, et transformations de tout ce qui ne bouge pas.
func _build() -> void:
	var inner := tile - GAP
	var steel := w.surface("iron", Color(0.22, 0.22, 0.24))
	var wall := []
	var tops := []
	var bands := []
	for c in cells:
		var p: Vector3 = c.pos
		for side in 4:
			var b := Basis(Vector3.UP, side * PI / 2)
			var out := b * Vector3(0, 0, inner / 2)
			wall.append(Transform3D(b, p + out + Vector3.UP * (MOUTH + DEPTH / 2)))
			bands.append(Transform3D(b, p + out * 1.01 + Vector3.UP * (MOUTH + 0.12)))
		tops.append(Transform3D(Basis(), p + Vector3.UP * (MineFloor.HEIGHT - 0.05)))
	_multi(Shapes.box(Vector3(inner, DEPTH, 0.08)), wall, steel)
	_multi(Shapes.box(Vector3(inner * 0.98, 0.22, 0.1)), bands, w.material(Color(0.85, 0.65, 0.1)))
	_multi(Shapes.box(Vector3(inner, 0.04, inner)), tops, w.material(Color.BLACK, false, true))
	var flaps := []
	for c in cells:
		for s in [-1, 1]:
			flaps.append(_flap(c.pos, s, 0.0))
	_flaps = _multi(Shapes.box(Vector3(inner / 2 - 0.02, 0.06, inner - 0.02)), flaps, steel).multimesh
	if _hazard == null:
		_hazard = Shader.new()
		_hazard.code = ArtShaders.HAZARD
		_cone = Shader.new()
		_cone.code = ArtShaders.CONE
	var mark := ShaderMaterial.new()
	mark.shader = _hazard
	mark.set_shader_parameter("tint", RED)
	var plane := PlaneMesh.new()
	_mark_size = inner - 0.1
	plane.size = Vector2.ONE * _mark_size
	mark.render_priority = 1  # par-dessus l'eau de l'inondation
	_marks = _multi(plane, [], mark, true).multimesh
	var beam := ShaderMaterial.new()
	beam.shader = _cone
	beam.set_shader_parameter("tint", RED)
	beam.set_shader_parameter("height", MOUTH)
	var cyl := CylinderMesh.new()  # à quatre pans : un cône carré, de la bouche au dessus du bloc (_beam)
	cyl.top_radius = inner * 0.36
	cyl.bottom_radius = size / sqrt(2.0)  # pas plus large que le bloc
	cyl.height = MOUTH
	cyl.radial_segments = 4
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	_cones = _multi(cyl, [], beam, true).multimesh


## Une MultiMesh de transforms (vide : une instance nulle par case, à allumer ; custom : données par instance).
func _multi(mesh: Mesh, at: Array, mat: Material, custom := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = at.size() if not at.is_empty() else cells.size()
	var r := tile * count / 2.0
	mm.custom_aabb = AABB(Vector3(-r, -0.5, -r), Vector3(r * 2.0, MineFloor.HEIGHT + 1.0, r * 2.0))  # instances nulles au départ
	for k in mm.instance_count:
		mm.set_instance_transform(k, at[k] if not at.is_empty() else _zero)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Trappe du côté s d'une case : charnière au bord de la bouche, ouverte de l'angle a.
func _flap(p: Vector3, s: int, a: float) -> Transform3D:
	var hw := (tile - GAP) / 2.0
	var hinge := Transform3D(Basis(), p + Vector3(s * hw, MOUTH, 0))
	return hinge * Transform3D(Basis(Vector3.BACK, s * a), Vector3(-s * hw / 2.0, -0.03, 0))


## Case sous le point p (coordonnées de l'étage), ou -1.
func cell_at(p: Vector3) -> int:
	var r := tile * count / 2.0
	var i := floori((p.x + r) / tile)
	var j := floori((p.z + r) / tile)
	return i * count + j if i >= 0 and j >= 0 and i < count and j < count else -1


## Annonce la chute de la case k dans time secondes ; ouverture et chute tiennent dans DROP_SHARE de l'annonce, la
## chute en fall s au plus (courte : le bloc part tard, on voit la zone avant lui). Mode keep : la dalle tombe en spot
## (coordonnées de l'étage ; par défaut le centre de la case) et se pose sur ce qui s'y trouve.
func warn(k: int, time: float, spot := Vector3.INF, fall := FALL) -> void:
	var c: Dictionary = cells[k]
	if keep:
		spot = c.pos if spot == Vector3.INF else spot
		c.spot = spot
		c.size = MineFloor.CELL
		var q := PhysicsRayQueryParameters3D.create(to_global(spot + Vector3.UP * MOUTH), to_global(spot + Vector3.DOWN), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		c.land = to_local(hit.position).y if hit else 0.0
	c.state = State.WARN
	c.t = 0.0
	c.warn = time
	var drop := minf(OPEN + fall, time * DROP_SHARE)
	c.open = drop * OPEN / (OPEN + fall)
	c.fall = drop - c.open
	_marks.set_instance_transform(k, _mark_at(k))


## Zone de la case k : au sol ; en mode keep, de la taille de la dalle, posée sur ce qui l'attend (le haut d'une pile,
## là où se tient le joueur) et toujours au-dessus de l'eau.
func _mark_at(k: int) -> Transform3D:
	var c: Dictionary = cells[k]
	if not keep:
		return Transform3D(Basis(), c.pos + Vector3.UP * (c.base + 0.015))
	var s := 2.0 * MineFloor.CELL / _mark_size
	return Transform3D(Basis.from_scale(Vector3(s, 1.0, s)), c.spot + Vector3.UP * (maxf(c.land, surface) + 0.03))


## Faisceau de la case k, de la bouche du caisson au dessus du bloc qui tombe.
func _beam(k: int) -> void:
	var c: Dictionary = cells[k]
	var top: float = c.block.position.y + c.size / 2.0
	var h := MOUTH - top
	if h <= 0.01:
		return  # le bloc sort à peine : il remplit la bouche
	var wide := 2.0 * MineFloor.CELL / size if keep else 1.0  # inondation : une dalle, pas un bloc à la taille de la case
	var b := Basis(Vector3.UP, PI / 4) * Basis.from_scale(Vector3(wide, h / MOUTH, wide))
	_cones.set_instance_transform(k, Transform3D(b, Vector3(c.spot.x, top + h / 2.0, c.spot.z)))


## Plus rien ne s'annonce ; les blocs déjà lâchés finissent leur chute.
func calm() -> void:
	for k in cells.size():
		if cells[k].state == State.WARN:
			cells[k].state = State.IDLE
			_unmark(k)


func _unmark(k: int) -> void:
	_marks.set_instance_transform(k, _zero)
	_cones.set_instance_transform(k, _zero)


## Bas du bloc qui tombe de la case k, en hauteur dans l'étage (INF : rien ne tombe).
func bottom(k: int) -> float:
	var b: Node3D = cells[k].block
	return b.position.y - cells[k].size / 2.0 if cells[k].state == State.FALL and b and b.visible else INF


func _process(delta: float) -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * PULSE)
	var noisy := -1  # case la plus proche du joueur qui a claqué ou s'est posée cette image
	var me := to_local(w.player.global_position)
	for k in cells.size():
		var c: Dictionary = cells[k]
		if c.state == State.IDLE:
			continue
		c.t += delta
		match c.state:
			State.WARN:
				_glow(k, c.t / c.warn, beat)
				if c.t >= c.warn - c.open - c.fall:  # le bloc part : il touchera le sol à la fin de l'annonce
					_drop(k)
			State.FALL:
				_glow(k, 1.0, beat)
				var a := minf(c.t / c.open, 1.0) * SWING
				_swing(k, a)
				if c.t >= c.open:
					var b: Node3D = c.block
					b.visible = true
					var u := minf((c.t - c.open) / c.fall, 1.0)
					b.position.y = lerpf(MOUTH + c.size / 2.0, c.land + c.size / 2.0, u * u)  # accélère
					_beam(k)
					if u >= 1.0:
						_land(k)
						if noisy < 0 or me.distance_to(c.pos) < me.distance_to(cells[noisy].pos):
							noisy = k
			State.SHUT:
				_swing(k, SWING * (1.0 - minf(c.t / SHUT, 1.0)))
				if c.t >= SHUT:
					c.state = State.IDLE
	if noisy >= 0 and me.distance_to(cells[noisy].pos) < NEAR:
		var at := to_global(cells[noisy].pos)
		w.sfx.at("land", at, -2.0)
		w.sfx.at("break", at, -6.0)
		w.player.shake(0.3, 0.3)


## Zone et faisceau de la case k ; rush (0 à 1) : avancée de l'annonce, les bandes s'emballent.
func _glow(k: int, rush: float, beat: float) -> void:
	rush = clampf(rush, 0.0, 1.0)
	var glow := 0.5 + 0.7 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * PULSE * (1.0 + rush)))
	_marks.set_instance_custom_data(k, Color(glow, rush, 0, 0))
	if keep:
		_marks.set_instance_transform(k, _mark_at(k))  # l'eau monte pendant l'annonce
	_cones.set_instance_custom_data(k, Color(0.6 + 0.6 * beat, 0, 0, 0))


func _swing(k: int, a: float) -> void:
	_flaps.set_instance_transform(k * 2, _flap(cells[k].pos, -1, a))
	_flaps.set_instance_transform(k * 2 + 1, _flap(cells[k].pos, 1, a))


func _drop(k: int) -> void:
	var c: Dictionary = cells[k]
	c.state = State.FALL
	c.t = 0.0
	var m := Economy.roll_material(w.blocks.spec, w.rng)  # un minerai de l'étage, comme la grille
	var b: Node3D
	if keep:  # une dalle de 2 × 2 blocs d'un mètre, du même minerai
		b = Node3D.new()
		for o in [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5)]:
			var cube := Blocks.model(w, m, FACES)
			cube.position = o
			cube.rotation.y = w.rng.randf_range(-0.04, 0.04)
			b.add_child(cube)
		b.set_meta("shade", b.get_child(0).get_meta("shade", 1.0))
		add_child(b)
	elif _pool.is_empty():
		b = Blocks.model(w, m, FACES)
		b.scale = Vector3.ONE * size / MineFloor.CELL
		add_child(b)
	else:
		b = _pool.pop_back()
		Blocks.paint(b, m)
	b.position = c.spot + Vector3.UP * (MOUTH + c.size / 2.0)
	b.rotation = Vector3(0, w.rng.randf_range(-0.12, 0.12), 0)
	b.visible = false
	c.block = b


## Posé : le bloc éclate en poussière (près du joueur seulement), les trappes se referment.
func _land(k: int) -> void:
	var c: Dictionary = cells[k]
	c.state = State.SHUT
	c.t = 0.0
	_unmark(k)
	var b: Node3D = c.block
	c.block = null
	if keep:
		placed.emit(k, b)
		return
	b.visible = false
	_pool.append(b)
	var p: Vector3 = c.pos
	if to_local(w.player.global_position).distance_to(p) < NEAR:
		w.dust(to_global(p + Vector3.UP * (c.land + 0.4)), MineFloor.GREY)
