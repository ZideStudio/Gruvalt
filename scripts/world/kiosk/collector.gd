class_name Collector
extends StaticBody3D
## Collecteur : bouche d'aspiration murale en briques noires. Il attire les pépites devant sa gueule (puis dans
## une part croissante de la salle avec la puissance d'aspiration), les avale (→ argent) : elles filent au fond de la
## gueule en noircissant (Engulf), puis on les voit remonter le conduit, qui se gonfle à leur passage (plus large pour
## un outil jeté dedans, avalé sans vente) ; l'inventaire s'y vend en expulsant ses pépites à l'aspirateur. La taille
## achetée au terminal l'agrandit tout entier : il se reconstruit alors. Origine = contre le mur, la gueule
## s'ouvre vers +z local. Coupé pendant un événement (set_powered) : il n'aspire ni ne vend plus rien.

const W := 1.8  # largeur, le long du mur
const H := 1.9
const D := 1.3  # profondeur
const MOUTH := Vector2(1.0, 0.7)  # ouverture, de y = 0,45 à 1,15
const RECESS := 0.55  # profondeur de la gueule
const LIFT := 0.3  # de loin, les pépites visent d'autant plus haut (par mètre, 3 m au plus) : elles passent au-dessus des blocs
const SLIP := 20  # frames physiques freinée contre le collecteur avant de le traverser

static var _brick: StandardMaterial3D
static var _brick_tex: ImageTexture

var world: MineFloor
var chimney_mat: Material
var suck: Area3D
var span := 0.0  # distance de la gueule au coin le plus lointain : la puissance 1 couvre toute la salle
var _k := 0.0  # échelle construite (taille du collecteur)
var powered := true
var _draft: CPUParticles3D  # poussière qui s'engouffre : elle s'arrête quand il est coupé
var _stuck := {}  # pépite → frames passées freinée contre lui (au-delà de SLIP : elle le traverse)


func setup(w: MineFloor) -> void:
	world = w
	span = Vector2(2, 1).length() * MineFloor.room_half(Economy.grid_size(w.level_floor))
	_build()
	if not w.rival.is_empty():  # salle voisine : décor, il n'aspire rien
		set_process(false)
		set_physics_process(false)


func _build() -> void:
	for c in get_children():
		c.free()
	_k = GameState.value("collector_size")
	var brick := _brick_material()
	brick.albedo_texture = _brick_tex
	var iron := world.material(Color(0.12, 0.12, 0.13))
	var front := D - RECESS / 2
	var top := 0.45 + MOUTH.y
	_piece(Vector3(W, H, D - RECESS), Vector3(0, H / 2, (D - RECESS) / 2), brick)
	_piece(Vector3(W, 0.45, RECESS), Vector3(0, 0.225, front), brick)
	_piece(Vector3(W, H - top, RECESS), Vector3(0, (H + top) / 2, front), brick)
	var side := (W - MOUTH.x) / 2
	for s in [-1, 1]:
		_piece(Vector3(side, MOUTH.y, RECESS), Vector3(s * (MOUTH.x + side) / 2, 0.45 + MOUTH.y / 2, front), brick)
	# Cerclages en fonte autour de la gueule et sur la façade.
	for y in [0.42, top + 0.03, H - 0.15]:
		world.look.detail(_piece(Vector3(W + 0.04, 0.07, 0.05), Vector3(0, y, D + 0.02), iron, false), 1)
	for s in [-1, 1]:
		world.look.detail(_piece(Vector3(0.07, MOUTH.y + 0.1, 0.05), Vector3(s * (MOUTH.x / 2 + 0.03), 0.45 + MOUTH.y / 2, D + 0.02), iron, false), 1)
	# Cheminée jusqu'au plafond (non agrandie en hauteur).
	var chimney := MineFloor.HEIGHT / _k - H
	chimney_mat = brick
	_piece(Vector3(0.5, chimney, 0.5), Vector3(0, H + chimney / 2, 0.35), brick)
	# Fond noir, sans lumière : on ne voit que la poussière aspirée.
	_piece(Vector3(MOUTH.x, MOUTH.y, 0.02), Vector3(0, 0.45 + MOUTH.y / 2, D - RECESS + 0.01), world.material(Color(0.01, 0.01, 0.012)), false)
	_piece(Vector3(MOUTH.x, 0.02, RECESS), Vector3(0, 0.46, front), world.material(Color(0.02, 0.02, 0.022)), false)
	var area := _area(Vector3(MOUTH.x, MOUTH.y, RECESS + 0.25), Vector3(0, 0.45 + MOUTH.y / 2, D - RECESS / 2 + 0.1))
	area.collision_mask |= ToolItem.LAYER  # un outil jeté dedans est avalé, jamais attiré (lourd)
	area.body_entered.connect(_on_body_entered)
	# Zone d'aspiration juste en face de la gueule (pas sur les côtés), et poussière qui s'y engouffre.
	suck = _area(Vector3(MOUTH.x, MOUTH.y + 0.2, 1.8), Vector3(0, 0.8, D + 0.8))
	var draft := CPUParticles3D.new()
	_draft = draft
	draft.emitting = powered
	var dm := BoxMesh.new()
	dm.size = Vector3.ONE * 0.02
	draft.mesh = dm
	draft.material_override = world.material(Color(0.6, 0.6, 0.62))
	draft.amount = 30
	draft.lifetime = 0.7
	draft.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	draft.emission_box_extents = Vector3(MOUTH.x / 2 + 0.2, MOUTH.y / 2 + 0.15, 0.1) * _k
	draft.direction = Vector3(0, 0, -1)
	draft.spread = 8
	draft.gravity = Vector3.ZERO
	draft.initial_velocity_min = 1.2
	draft.initial_velocity_max = 2.0
	draft.position = Vector3(0, 0.45 + MOUTH.y / 2, D + 0.7) * _k
	add_child(draft)
	world.look.detail(draft, 2)


## Zone qui détecte les pépites (dimensions avant mise à l'échelle).
func _area(size: Vector3, pos: Vector3) -> Area3D:
	var shape := BoxShape3D.new()
	shape.size = size * _k
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos * _k
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Fragment.LAYER
	area.add_child(col)
	add_child(area)
	return area


## Coupé (événement) : plus d'aspiration ni de vente, plus de courant d'air ; ce qui entre dans la gueule y reste.
func set_powered(on: bool) -> void:
	powered = on
	set_physics_process(on and world.rival.is_empty())
	if is_instance_valid(_draft):
		_draft.emitting = on


func _process(_delta: float) -> void:
	if GameState.value("collector_size") != _k:
		_build()


## Puissance d'aspiration : la sienne, sauf si le terminal l'a donnée au collecteur de stockage (en service).
func reach() -> float:
	if GameState.pull_storage and is_instance_valid(world.storage) and world.storage.powered:
		return 0.0
	return GameState.value("collector_power")


## Fond de la gueule, là où vont les pépites (position globale).
func mouth() -> Vector3:
	return to_global(Vector3(0, 0.45 + MOUTH.y / 2, D - RECESS) * _k)


## Aspiration : les pépites devant la gueule, celles à portée (puissance × span), toutes au niveau maximal.
## Celles que le joueur porte ou aspire lui restent.
func _physics_process(_delta: float) -> void:
	var target := mouth()
	var power := reach()
	var speed: float = Economy.data.collector_speed * (1.0 + GameState.value("collector_power") * Economy.data.collector_speed_bonus)
	var near := {}  # dictionnaires : recherche directe, plutôt qu'un parcours par pépite
	for b in suck.get_overlapping_bodies():
		near[b] = true
	var held := {}
	for h in world.player.held:
		held[h] = true
	var frame := Engine.get_physics_frames()
	var stuck := {}
	for f in world.pool:
		if not f.active or held.has(f) or frame - f.claimed < 3 or frame - f.pulled < 3:
			continue
		var to := target - f.global_position
		var d := to.length()
		if absf(to.y) > MineFloor.HEIGHT or not (power >= 1.0 or d < power * span or near.has(f)):
			continue
		var n: int = _stuck.get(f, 0)
		if n >= SLIP or (d < 2.0 * _k and f.linear_velocity.length() < speed * 0.3):
			n += 1
			if n == SLIP:  # coincée malgré tout : elle traverse les briques jusqu'à la gueule
				f.slip(self, SLIP * 3.0 / Engine.physics_ticks_per_second)
			if n < SLIP * 4:
				stuck[f] = n
		var e := _entry(to_local(f.global_position) / _k) if n < SLIP and d < 3.0 * _k else Vector3.INF
		if e != Vector3.INF:
			to = to_global(e * _k) - f.global_position
		elif d > 2.0:
			to.y += minf(d * LIFT, 3.0)
		f.linear_velocity = to.normalized() * speed
		f.towed = frame
	_stuck = stuck


## Pépite proche mais pas en face de l'ouverture (au-dessus, à côté, sur le collecteur, au sol) : elle vise d'abord
## le devant de la gueule, à sa hauteur, et glisse le long de la façade au lieu de s'y écraser. Vector3.INF : tout
## droit au fond. p et le point rendu : position locale avant mise à l'échelle.
func _entry(p: Vector3) -> Vector3:
	var inside := p.z < D and absf(p.x) < MOUTH.x / 2 and p.y > 0.45 and p.y < 0.45 + MOUTH.y
	if inside or p.z > D + 1.2 or absf(p.x) > W / 2 + 1.0:
		return Vector3.INF
	var m := Fragment.SIZE / _k
	var e := Vector3(clampf(p.x, m - MOUTH.x / 2, MOUTH.x / 2 - m), clampf(p.y, 0.45 + m, 0.45 + MOUTH.y - m), D + 0.3)
	if absf(e.x - p.x) < 0.01 and absf(e.y - p.y) < 0.01:
		return Vector3.INF
	return e


## Fait remonter n pépites dans le conduit : chacune gonfle le tuyau en passant (6 au plus à la fois) ; wide : un
## outil, bosse plus large et plus haute, qui monte plus lentement.
func pulse(n: int, wide := false) -> void:
	var top := MineFloor.HEIGHT
	for k in mini(n, 6):
		var bulge := MeshInstance3D.new()
		var bm := Shapes.rounded_box((Vector3(0.82, 0.55, 0.82) if wide else Vector3(0.62, 0.3, 0.62)) * _k)
		bulge.mesh = bm
		bulge.material_override = chimney_mat
		bulge.position = Vector3(0, H, 0.35) * _k
		bulge.scale = Vector3(0.8, 1, 0.8)
		add_child(bulge)
		var t := bulge.create_tween()
		t.tween_interval(k * 0.15)
		t.tween_property(bulge, "scale", Vector3.ONE, 0.1)
		t.tween_property(bulge, "position:y", top - 0.2, 1.3 if wide else 0.9).set_trans(Tween.TRANS_SINE)
		t.tween_property(bulge, "scale", Vector3(0.8, 1, 0.8), 0.1)
		t.tween_callback(bulge.queue_free)


## Pièce de brique ou de fonte, aux dimensions avant mise à l'échelle.
func _piece(size: Vector3, pos: Vector3, mat: Material, collide := true) -> MeshInstance3D:
	var bm := Shapes.rounded_box(size * _k)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos * _k
	add_child(mi)
	if collide:
		var shape := BoxShape3D.new()
		shape.size = size * _k
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = pos * _k
		add_child(col)
	return mi


## Briques pixel-art générées (64×64, filtrage au plus proche), plaquées en triplanaire.
static func _brick_material() -> StandardMaterial3D:
	if _brick:
		return _brick
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for row in 8:
		var shift := 8 if row % 2 == 1 else 0
		for b in 5:
			var c := Color(0.11, 0.105, 0.1).lightened(rng.randf() * 0.08)
			for y in 8:
				for x in 16:
					var px := (b * 16 + x - shift + 64) % 64
					var mortar := y == 7 or x == 15
					img.set_pixel(px, row * 8 + y, Color(0.24, 0.22, 0.2) if mortar else c.darkened(rng.randf() * 0.1))
	_brick = StandardMaterial3D.new()
	_brick_tex = ImageTexture.create_from_image(img)
	_brick.albedo_texture = _brick_tex
	_brick.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_brick.uv1_triplanar = true
	_brick.uv1_scale = Vector3.ONE * 1.5
	return _brick


func _on_body_entered(body: Node3D) -> void:
	var it := body as ToolItem
	if it and not it.gone and powered:  # sans vente : rendu par l'extracteur (Items)
		it.gone = true
		world.sfx.at("whoosh", it.global_position, -8.0, 0.1)
		world.dust(it.global_position, Color(0.45, 0.44, 0.42))
		_swallow.call_deferred(it)
		return
	var f := body as Fragment
	if f == null or not f.active or not powered:
		return
	f.active = false
	GameState.money += f.value
	GameState.happened.emit("sell")
	GameState.journal.record("sell", f.mat)
	GameState.journal.record("earn", "", f.value)
	GameState.journal.count_sale(GameState.phase, GameState.floor_num, f.value)
	if f.gravity_scale < 1.0 and world.player.global_position.distance_to(global_position) >= float(Missions.cfg().trick_range):
		GameState.journal.record("trick")  # expulsée à l'aspistolet (encore en vol plané), de loin
	world.sfx.at("whoosh", f.global_position, -14.0, 0.1)
	world.dust(f.global_position, Economy.color(f.mat))
	_engulf.call_deferred(f, Economy.color(f.mat))


## Après les contacts : la pépite file au fond de la gueule, puis remonte le conduit.
func _engulf(f: Fragment, c: Color) -> void:
	Engulf.of(world).fragment(f, c, throat(f.global_position, false), pulse.bind(1))


func _swallow(it: ToolItem) -> void:
	if is_instance_valid(it):
		Engulf.of(world).item(it, throat(it.global_position, true), pulse.bind(1, true))


## Chemin d'avalement (Engulf) de ce qui entre en p (global) : [entrée, fond, hauteur de l'ouverture]. Un outil vise
## le centre ; les pépites, chacune en face d'elle (sans se croiser).
func throat(p: Vector3, center: bool) -> Array:
	var l := to_local(p) / _k
	var x := 0.0 if center else clampf(l.x, -MOUTH.x * 0.3, MOUTH.x * 0.3)
	var y := 0.45 + MOUTH.y / 2 if center else clampf(l.y, 0.45 + MOUTH.y * 0.25, 0.45 + MOUTH.y * 0.75)
	return [to_global(Vector3(x, y, D) * _k), to_global(Vector3(x, y, D - RECESS + 0.05) * _k), MOUTH.y * _k]

