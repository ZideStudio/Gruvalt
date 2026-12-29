class_name Collector
extends StaticBody3D
## Collecteur : machine d'aspiration murale (CollectorModel, conduit : CollectorPipe). Il attire les pépites devant sa
## gueule, là seulement, et les avale (→ argent) : elles filent au fond de la gueule en noircissant (Engulf), puis on
## les voit remonter le conduit, qui se gonfle à leur passage (plus large pour un outil jeté dedans, avalé sans vente) ;
## l'inventaire s'y vend en expulsant ses pépites à l'aspirateur. Sans amélioration : taille et puissance reviendront en
## prestige (_k garde l'échelle). Origine = contre le mur, la gueule s'ouvre vers +z local. Coupé pendant une épreuve
## (set_powered) : il n'aspire ni ne vend plus rien.

const W := 1.8  # largeur, le long du mur
const H := 1.9
const D := 1.3  # profondeur
const MOUTH := Vector2(1.0, 0.7)  # ouverture, de y = LIP à 1,15
const LIP := 0.45  # bas de la gueule
const RECESS := 0.55  # profondeur de la gueule
const LIFT := 0.3  # de loin, les pépites visent d'autant plus haut (par mètre, 3 m au plus) : elles passent au-dessus des blocs
const SLIP := 20  # frames physiques freinée contre le collecteur avant de le traverser

var world: MineFloor
var pipe: CollectorPipe
var leds: Array[StandardMaterial3D] = []  # voyants : sous tension, vente, coupé (CollectorModel)
var suck: Area3D
var _k := 1.0  # échelle de la machine : 1, taille fixe (une amélioration de prestige la fera grandir)
var powered := true
var _draft: CPUParticles3D  # poussière qui s'engouffre : elle s'arrête quand il est coupé
var _stuck := {}  # pépite → frames passées freinée contre lui (au-delà de SLIP : elle le traverse)
var screens: MarketScreens  # écrans de la Bourse, sur ses flancs
var tally: CollectorTally  # petit écran des ventes en cours, sur la façade
var _flash := 0.0  # voyant de vente encore allumé (s)


func setup(w: MineFloor) -> void:
	world = w
	_build()
	if not w.rival.is_empty():  # salle voisine : décor, il n'aspire rien
		set_process(false)
		set_physics_process(false)


func _build() -> void:
	for c in get_children():
		c.free()
	CollectorModel.build(self)
	pipe = CollectorPipe.new()
	add_child(pipe)
	pipe.setup(self)
	var area := _area(Vector3(MOUTH.x, MOUTH.y, RECESS + 0.25), Vector3(0, LIP + MOUTH.y / 2, D - RECESS / 2 + 0.1))
	area.collision_mask |= ToolItem.LAYER  # un outil jeté dedans est avalé, jamais attiré (lourd)
	area.body_entered.connect(_on_body_entered)
	# Zone d'aspiration juste en face de la gueule (pas sur les côtés), et poussière qui s'y engouffre.
	suck = _area(Vector3(MOUTH.x, MOUTH.y + 0.2, 1.8), Vector3(0, 0.8, D + 0.8))
	_draft = CollectorModel.draft(self)
	CollectorSkins.dress(self)
	screens = MarketScreens.attach(self)
	tally = CollectorTally.attach(self)
	_show_power()


## Skin de la salle changé : reconstruit à ses couleurs.
func rebuild() -> void:
	_build()
	_draft.emitting = powered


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


## Coupé (épreuve) : plus d'aspiration ni de vente, plus de courant d'air ; ce qui entre dans la gueule y reste.
func set_powered(on: bool) -> void:
	powered = on
	set_physics_process(on and world.rival.is_empty())
	if is_instance_valid(_draft):
		_draft.emitting = on
	_show_power()


## Voyants : vert sous tension, rouge coupé ; l'ambre s'allume un instant à chaque vente.
func _show_power() -> void:
	if leds.size() < 3:
		return
	leds[0].emission_enabled = powered
	leds[1].emission_enabled = _flash > 0.0
	leds[2].emission_enabled = not powered


func _process(delta: float) -> void:
	if GameState.market.get("news", false) and world.rival.is_empty() and is_instance_valid(world.player) \
			and world.player.global_position.distance_to(global_position) < float(Market.cfg().notice) * _k:
		_notice()
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_show_power()


## Le cours a changé depuis notre dernier passage : un signal, une fois, quand on approche ou qu'on vend.
func _notice() -> void:
	GameState.market.news = false
	if Market.is_open():
		world.sfx.at("synth_market_news", to_global(Vector3(0, MarketScreens.Y, D / 2) * _k), -4.0)


## Fond de la gueule, là où vont les pépites (position globale).
func mouth() -> Vector3:
	return to_global(Vector3(0, LIP + MOUTH.y / 2, D - RECESS) * _k)


## Aspiration : les pépites devant la gueule (zone suck) ; celles que le joueur porte ou aspire lui restent.
func _physics_process(_delta: float) -> void:
	var near := suck.get_overlapping_bodies()
	if near.is_empty():
		_stuck.clear()
		return
	var target := mouth()
	var speed: float = Economy.data.collector_speed
	var frame := Engine.get_physics_frames()
	var stuck := {}
	for body in near:
		var f := body as Fragment
		if f == null or not f.active or f in world.player.held or frame - f.claimed < 3 or frame - f.pulled < 3:
			continue
		var to := target - f.global_position
		var d := to.length()
		var n: int = _stuck.get(f, 0)
		if n >= SLIP or (d < 2.0 * _k and f.linear_velocity.length() < speed * 0.3):
			n += 1
			if n == SLIP:  # coincée malgré tout : elle traverse la carcasse jusqu'à la gueule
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
	var inside := p.z < D and absf(p.x) < MOUTH.x / 2 and p.y > LIP and p.y < LIP + MOUTH.y
	if inside or p.z > D + 1.2 or absf(p.x) > W / 2 + 1.0:
		return Vector3.INF
	var m := Fragment.SIZE / _k
	var e := Vector3(clampf(p.x, m - MOUTH.x / 2, MOUTH.x / 2 - m), clampf(p.y, LIP + m, LIP + MOUTH.y - m), D + 0.3)
	if absf(e.x - p.x) < 0.01 and absf(e.y - p.y) < 0.01:
		return Vector3.INF
	return e


## Fait remonter n pépites dans le conduit, qui se gonfle à leur passage ; wide : un outil (CollectorPipe).
func pulse(n: int, wide := false) -> void:
	if is_instance_valid(pipe):
		pipe.pulse(n, wide)


## Pièce de la machine, aux dimensions avant mise à l'échelle.
func _piece(size: Vector3, pos: Vector3, mat: Material, collide := true) -> MeshInstance3D:
	var bm := Shapes.box(size * _k)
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
	var paid := Market.price(f.mat, f.value / f.count) * f.count  # au cours du marché, prix rond par pépite
	var tier := Market.tier(f.mat)
	Market.sold(f.mat, paid, f.count)  # sans le bonus « Bonne affaire » : il ne fait pas baisser le cours plus vite
	paid = roundf(paid / f.count * world.bonuses.mult("sale")) * f.count
	GameState.money += paid
	tally.add(paid)
	GameState.happened.emit("sell")
	GameState.journal.record("sell", f.mat, f.count)
	if f.mat == Shortage.ore():
		GameState.journal.record("short", f.mat, f.count)
	GameState.journal.record("earn", "", paid)
	GameState.journal.count_sale(GameState.phase, GameState.floor_num, paid)
	_count_shot(f)
	_flash = 0.15
	_show_power()
	world.sfx.at("synth_sell_%d" % tier, f.global_position, -9.0, 0.04)  # son du cours de la pépite
	if GameState.market.get("news", false):
		_notice()
	world.dust(f.global_position, Economy.color(f.mat))
	_engulf.call_deferred(f, Economy.color(f.mat))


## Missions d'adresse : vendue de loin, expulsée à l'aspistolet (encore en vol plané) ou lancée à la main.
func _count_shot(f: Fragment) -> void:
	var d := world.player.global_position.distance_to(global_position)
	if f.gravity_scale < 1.0:
		if d >= float(Missions.cfg().trick_range):
			GameState.journal.record("trick", "", f.count)
	elif f.thrown() and d >= float(Missions.cfg().throw_range):
		GameState.journal.record("throw", "", f.count)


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
	var y := LIP + MOUTH.y / 2 if center else clampf(l.y, LIP + MOUTH.y * 0.25, LIP + MOUTH.y * 0.75)
	return [to_global(Vector3(x, y, D) * _k), to_global(Vector3(x, y, D - RECESS + 0.05) * _k), MOUTH.y * _k]

