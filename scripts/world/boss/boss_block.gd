class_name BossBlock
extends Node3D
## Bloc géant du boss (BossTrial), au centre de la salle, origine au centre de sa base : un cube de roche sombre couvert
## de pépites noires (BossNubs). Il tombe de l'extracteur géant et file le joueur pris dessous contre les murs (BlockFall.blast) ;
## entre deux faces, il y remonte (le grand écran se voit) puis retombe. Battu, il explose en éclats noirs qui
## rebondissent partout ; temps écoulé, il remonte dans l'extracteur pour de bon.

signal landed  ## posé au sol après sa chute

const TONE := 0.45  # éclat de sa roche (ArtStyle.rock_shade) : plus sombre que le plus rare des minerais
const BLOW := Vector2(40.0, 7.5)  # joueur pris dessous : vitesse vers les murs, puis vers le haut (m/s), pire que sous un bloc
const RISE := 1.4  # remontée dans l'extracteur (s)
const SHARDS := 90  # éclats de l'explosion
const SHARD_LIFE := Vector2(2.5, 4.5)  # avant de partir en poussière (s)
const SHARD_SPEED := Vector2(6.0, 14.0)  # vitesse des éclats, depuis le centre (m/s)
const LOOT_SPEED := Vector2(3.0, 7.0)  # pépites lâchées à l'explosion (m/s)

var w: MineFloor
var size := 0.0  # côté (m), propre à chaque boss (balance.json : bosses) ; il passe entre les trappes de l'extracteur géant
var rig := Node3D.new()  # tout ce qui tombe, remonte ou disparaît
var _fall: Tween
var body := StaticBody3D.new()
var rock := MeshInstance3D.new()
var nubs := BossNubs.new()
var _out := Vector3.ZERO  # joueur touché : direction où il file, jusqu'à être sorti de sa place (nulle : pas touché)
var _shards := []  # [corps, instant où il part en poussière (s)]


## Bloc du boss de l'étage f, sous parent, à son premier visage. Le hasard de ses pépites, de sa roche et de ses traits
## est tiré d'une graine propre à ce combat (key) : celui de la salle de monitoring (statue) est exactement le même.
static func make(parent: Node, world: MineFloor, f: int) -> BossBlock:
	var spec := Economy.boss(f)
	var b := BossBlock.new()
	parent.add_child(b)
	b.nubs.single = bool(spec.single)
	b.nubs.gold = int(spec.gold)
	b.nubs.quad = int(spec.frenzy) > 0
	b.nubs.stages = BossTrial.stages_of(spec)
	b.nubs.key = key(f)
	seed(b.nubs.key)
	b.setup(world, int(spec.nubs), float(spec.size))
	b.nubs.show_face(0)
	randomize()
	return b


## Graine du prochain combat contre le boss de l'étage f : elle change à chaque échec, phase et prestige.
static func key(f: int) -> int:
	return hash([f, GameState.phase, GameState.prestige, GameState.prestige_extra, GameState.prisoner, int(GameState.boss_fails.get(str(f), 0))])


## Le même, en décor sur le calque de l'étage de maintenance (ControlPile) : ni collision, ni coup possible.
static func statue(parent: Node, world: MineFloor, f: int) -> BossBlock:
	var b := make(parent, world, f)
	b.rig.visible = true
	for n in b.find_children("*", "GeometryInstance3D", true, false):
		n.layers = MineFloor.DARK
	b.nubs.process_mode = Node.PROCESS_MODE_DISABLED
	return b


## Construit hors de l'arbre (statue), le moteur rallume ses process en y entrant : sans cela, sans éclats à suivre,
## il se supprimerait aussitôt.
func _ready() -> void:
	set_process(false)
	set_physics_process(false)


## Statue en vue (on) : ses pépites rouges, celles du début du combat, clignotent.
func pose(on: bool) -> void:
	if on and nubs.live.is_empty():
		nubs.stage(0)
		for f in nubs.live:
			for s in nubs.slots[f]:
				if s.hit.collision_layer != 0:
					s.mesh.material_override = nubs.red_mat  # déjà rouge : on ne fait que passer devant
		for n in find_children("*", "StaticBody3D", true, false):
			n.collision_layer = 0
	nubs.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func setup(world: MineFloor, count: int, side: float) -> void:
	w = world
	size = side
	rig.visible = false
	add_child(rig)
	rock.mesh = w.cube(size)
	rock.material_override = w.surface("rock", MineFloor.GREY)
	rock.set_instance_shader_parameter("seed", Vector3(randf(), randf(), randf()) * 50.0)
	rock.set_instance_shader_parameter("tone", TONE)
	body.add_child(rock)
	var col := CollisionShape3D.new()
	col.shape = w.shape(size)
	body.add_child(col)
	body.position.y = size / 2.0
	body.collision_layer = 0  # solide une fois posé, sa place libre
	body.set_meta("on_hit", _thud)
	body.set_meta("manual", true)  # pas de frappe continue (PickAuto)
	rig.add_child(body)
	rig.add_child(nubs)
	nubs.setup(w, size, count)
	set_process(false)  # le temps de l'explosion seulement
	set_physics_process(false)  # le temps de chasser le joueur seulement


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Largage (au début, puis après chaque épreuve) : caché dans l'extracteur, il tombe à l'ouverture des trappes ; le
## joueur n'est chassé de sa place qu'au contact du bloc.
func drop() -> void:
	rig.position.y = Extractor.MOUTH_Y + 0.05
	rig.visible = true
	w.extractor.spit()
	_chase(true)
	_out = Vector3.ZERO
	_fall = rig.create_tween()
	_fall.tween_property(rig, "position:y", 0.0, Extractor.FALL).set_delay(Extractor.OPEN) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall.tween_callback(_landed)


## Posé : les blocs d'une épreuve (remplissez l'ascenseur) partent en poussière, les pépites prises dessous filent
## vers les murs.
func _landed() -> void:
	w.blocks.clear()
	w.player.shake(0.8)
	w.sfx.at("land", to_global(Vector3.UP), 4.0, 0.05)
	w.sfx.at("break", to_global(Vector3.UP), 0.0, 0.05)
	w.sfx.hit(Sfx.HITS, to_global(Vector3.UP))
	_ring(Color(0.5, 0.5, 0.5))
	_crush()
	landed.emit()


## Poussière tout autour de la base.
func _ring(c: Color) -> void:
	for k in 8:
		var a := k * TAU / 8.0
		w.dust(to_global(Vector3(cos(a), 0.0, sin(a)) * size * 0.6 + Vector3.UP * 0.1), c)


## Pépites prises dans sa place : elles filent vers les murs, comme sous un bloc qui tombe.
func _crush() -> void:
	w.blocks.fall.crush(position + Vector3.UP * size / 2.0, Vector3.ONE * size / 2.0, [body])


## Il remonte dans l'extracteur, trappes grandes ouvertes, dans un souffle d'air comprimé ; gone (temps écoulé) : il
## disparaît, sinon il y attend le prochain largage.
func retreat(gone := false) -> void:
	_chase(false)
	if _fall:
		_fall.kill()  # boss fui pendant la chute du bloc
	body.collision_layer = 0
	nubs.stop()
	w.extractor.spit(RISE)
	w.sfx.at("lift", w.extractor.global_position, 2.0, 0.05)
	var t := rig.create_tween()
	t.tween_property(rig, "position:y", Extractor.MOUTH_Y + 0.05, RISE).set_delay(Extractor.OPEN) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(queue_free if gone else rig.hide)


## Battu : il vole en éclats noirs qui rebondissent partout, puis partent en poussière.
func explode() -> void:
	_chase(false)
	body.collision_layer = 0
	rig.visible = false
	set_process(true)
	var center := to_global(Vector3.UP * size / 2.0)
	w.player.shake(1.0)
	w.sfx.at("break", center, 4.0, 0.05)
	w.sfx.at("whoosh", center)
	w.sfx.hit(Sfx.HITS, center)
	for k in 10:
		w.dust(center + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * size * 0.4, BossNubs.BLACK)
	for k in SHARDS:
		_shard(center)


## En explosant, il lâche count pépites (balance.json : loot), du minerai de l'étage f, dans toute la salle.
func loot(count: int, f: int) -> void:
	var center := global_position + Vector3.UP * size / 2.0
	for k in count:
		var m := Economy.roll_material(f, w.rng)
		GameState.journal.find("ore:" + m)
		var dir := Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)).normalized()
		w.spawn_fragment(m, Economy.fragment_value(m, f), center + dir * size * 0.3,
			dir * randf_range(LOOT_SPEED.x, LOOT_SPEED.y))


func _shard(center: Vector3) -> void:
	var from := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * size * 0.45
	var rb := RigidBody3D.new()
	rb.collision_layer = 0  # personne ne les heurte, eux rebondissent sur la salle
	rb.collision_mask = 1
	var mi := MeshInstance3D.new()
	mi.mesh = w.cube(BossNubs.SIZE)
	mi.material_override = w.material(BossNubs.BLACK)
	rb.add_child(mi)
	var col := CollisionShape3D.new()
	col.shape = w.shape(BossNubs.SIZE)
	rb.add_child(col)
	add_child(rb)
	rb.global_position = center + from
	rb.linear_velocity = from.normalized() * randf_range(SHARD_SPEED.x, SHARD_SPEED.y) + Vector3.UP * randf_range(3.0, 8.0)
	rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 12.0
	_shards.append([rb, _now() + randf_range(SHARD_LIFE.x, SHARD_LIFE.y)])


## Coup de pioche dans la roche : rien ne casse.
func _thud(point: Vector3) -> void:
	w.dust(point, MineFloor.GREY)
	w.sfx.hit(1, point)


func _process(_delta: float) -> void:
	var now := _now()
	for s in _shards.filter(func(e): return now >= e[1]):
		if randf() < 0.3:  # pas un nuage par éclat
			w.dust(s[0].global_position, BossNubs.BLACK)
		s[0].queue_free()
		_shards.erase(s)
	if _shards.is_empty():
		queue_free()


## Après le tourbillon (BossScatter) : de nouveau solide, une fois sa place libre.
func settle() -> void:
	_chase(true)


## Le joueur est filé contre les murs quand le bloc l'atteint, et de nouveau s'il y revient (on), le temps que le bloc
## redevienne solide.
func _chase(on: bool) -> void:
	set_physics_process(on)


## Posé et sa place libre, le bloc redevient solide.
func _physics_process(delta: float) -> void:
	var half := size / 2.0 + BlockFall.BODY
	var p := to_local(w.player.global_position)
	if _out == Vector3.ZERO and absf(p.x) < half and absf(p.z) < half and p.y <= size + 1.0 \
			and BlockFall.reaches(w, w.level.to_local(rig.global_position).y):
		_out = BlockFall.strike(w)
	if _out != Vector3.ZERO and not BlockFall.blast(w, half, _out, delta, BLOW):
		_out = Vector3.ZERO
	p = to_local(w.player.global_position)
	if rig.position.y == 0.0 and (absf(p.x) >= half or absf(p.z) >= half or p.y > size):
		_chase(false)
		body.collision_layer = 1
