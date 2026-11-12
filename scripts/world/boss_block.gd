class_name BossBlock
extends Node3D
## Bloc géant du boss (BossEvent), au centre de la salle, origine au centre de sa base : un cube de roche sombre couvert
## de pépites noires (BossNubs). Il tombe de l'extracteur géant ; entre deux faces, il passe en hologramme bleuté (on
## voit le grand écran à travers, on le traverse), puis réapparaît en chassant le joueur de sa place (BlockFall.repel).
## Battu, il explose en éclats noirs qui rebondissent partout ; temps écoulé, il remonte dans l'extracteur.

signal landed  ## posé au sol après sa chute

const SIZE := 4.5  # côté (m) : il passe entre les trappes de l'extracteur géant
const TONE := 0.45  # éclat de sa roche (ArtStyle.rock_shade) : plus sombre que le plus rare des minerais
const RISE := 1.4  # remontée dans l'extracteur, temps écoulé (s)
const SHARDS := 90  # éclats de l'explosion
const SHARD_LIFE := Vector2(2.5, 4.5)  # avant de partir en poussière (s)
const SHARD_SPEED := Vector2(6.0, 14.0)  # vitesse des éclats, depuis le centre (m/s)
## Hologramme : bleu translucide, bords et arêtes plus vifs, lignes qui défilent ; flash : éclat du passage.
const GHOST := """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.3, 0.7, 1.0);
uniform float half_size = 2.25;
uniform float flash = 0.0;
varying vec3 lp;
void vertex() {
	lp = VERTEX;
}
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 a = step(vec3(0.985), abs(lp) / half_size);
	float edge = step(2.0, a.x + a.y + a.z);
	float line = step(0.7, fract(wp.y * 4.0 - TIME * 0.6));
	ALBEDO = tint * (1.0 + rim + edge * 2.0 + flash * 2.0);
	ALPHA = clamp(0.1 + rim * 0.3 + line * 0.05 + edge * 0.6 + flash * 0.7, 0.0, 1.0);
}
"""

static var _ghost_shader: Shader

var w: MineFloor
var rig := Node3D.new()  # tout ce qui tombe, remonte ou disparaît
var body := StaticBody3D.new()
var rock := MeshInstance3D.new()
var nubs := BossNubs.new()
var ghost := ShaderMaterial.new()
var _shards := []  # [corps, instant où il part en poussière (s)]


func setup(world: MineFloor, count: int) -> void:
	w = world
	rig.visible = false
	add_child(rig)
	rock.mesh = w.cube(SIZE)
	rock.material_override = w.surface("rock", MineFloor.GREY)
	rock.set_instance_shader_parameter("seed", Vector3(randf(), randf(), randf()) * 50.0)
	rock.set_instance_shader_parameter("tone", TONE)
	body.add_child(rock)
	var col := CollisionShape3D.new()
	col.shape = w.shape(SIZE)
	body.add_child(col)
	body.position.y = SIZE / 2.0
	body.collision_layer = 0  # solide une fois posé, sa place libre
	body.set_meta("on_hit", _thud)
	rig.add_child(body)
	rig.add_child(nubs)
	nubs.setup(w, SIZE, count)
	if _ghost_shader == null:
		_ghost_shader = Shader.new()
		_ghost_shader.code = GHOST
	ghost.shader = _ghost_shader
	ghost.set_shader_parameter("half_size", SIZE / 2.0)
	set_process(false)  # le temps de l'explosion seulement
	set_physics_process(false)  # le temps de chasser le joueur seulement


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Largage : caché dans l'extracteur, il tombe à l'ouverture des trappes ; le joueur est chassé de sa place.
func drop() -> void:
	rig.position.y = Extractor.MOUTH_Y + 0.05
	rig.visible = true
	w.extractor.spit()
	_chase(true)
	var t := rig.create_tween()
	t.tween_property(rig, "position:y", 0.0, Extractor.FALL).set_delay(Extractor.OPEN) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_landed)


func _landed() -> void:
	w.player.shake(0.8)
	w.sfx.at("break", to_global(Vector3.UP), 0.0, 0.05)
	w.sfx.hit(Sfx.HITS, to_global(Vector3.UP))
	_ring(Color(0.5, 0.5, 0.5))
	_crush()
	landed.emit()


## Poussière tout autour de la base.
func _ring(c: Color) -> void:
	for k in 8:
		var a := k * TAU / 8.0
		w.dust(to_global(Vector3(cos(a), 0.0, sin(a)) * SIZE * 0.6 + Vector3.UP * 0.1), c)


## Pépites prises dans sa place : elles filent vers les murs, comme sous un bloc qui tombe.
func _crush() -> void:
	w.blocks.fall.crush(position + Vector3.UP * SIZE / 2.0, Vector3.ONE * SIZE / 2.0, [body])


## Hologramme bleuté : on voit le grand écran à travers et on le traverse.
func hologram() -> void:
	_chase(false)
	body.collision_layer = 0
	rock.material_override = ghost
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nubs.ghost(ghost)
	ghost.set_shader_parameter("flash", 1.0)
	create_tween().tween_method(func(k: float): ghost.set_shader_parameter("flash", k), 1.0, 0.0, 0.6)
	w.sfx.at("whoosh", to_global(Vector3.UP * SIZE / 2.0))


## De nouveau en roche, d'un bond ; le joueur qui s'y trouve en est chassé. Les blocs d'un événement (remplissez
## l'ascenseur) partent en poussière et les pépites prises dedans filent vers les murs.
func solidify() -> void:
	rock.material_override = w.surface("rock", MineFloor.GREY)
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	nubs.ghost(null)
	w.blocks.clear()
	_crush()
	_chase(true)
	rig.position.y = 0.25
	rig.create_tween().tween_property(rig, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_ring(Color(0.4, 0.6, 0.8))
	w.player.shake(0.4)
	w.sfx.at("whoosh", to_global(Vector3.UP * SIZE / 2.0))
	w.sfx.at("break", to_global(Vector3.UP), -6.0, 0.05)


## Temps écoulé : il remonte dans l'extracteur, trappes grandes ouvertes, et disparaît.
func retreat() -> void:
	_chase(false)
	body.collision_layer = 0
	nubs.stop()
	w.extractor.spit(RISE)
	var t := rig.create_tween()
	t.tween_property(rig, "position:y", Extractor.MOUTH_Y + 0.05, RISE).set_delay(Extractor.OPEN) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(queue_free)


## Battu : il vole en éclats noirs qui rebondissent partout, puis partent en poussière.
func explode() -> void:
	_chase(false)
	body.collision_layer = 0
	rig.visible = false
	set_process(true)
	var center := to_global(Vector3.UP * SIZE / 2.0)
	w.player.shake(1.0)
	w.sfx.at("break", center, 4.0, 0.05)
	w.sfx.at("whoosh", center)
	w.sfx.hit(Sfx.HITS, center)
	for k in 10:
		w.dust(center + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * SIZE * 0.4, BossNubs.BLACK)
	for k in SHARDS:
		_shard(center)


func _shard(center: Vector3) -> void:
	var from := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * SIZE * 0.45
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


## Le joueur est chassé de sa place, et repoussé s'il y revient (on), le temps que le bloc redevienne solide.
func _chase(on: bool) -> void:
	set_physics_process(on)


## Posé et sa place libre, le bloc redevient solide.
func _physics_process(delta: float) -> void:
	var half := SIZE / 2.0 + BlockFall.BODY
	BlockFall.repel(w, half, SIZE + 1.0, delta)
	var p := to_local(w.player.global_position)
	if rig.position.y == 0.0 and (absf(p.x) >= half or absf(p.z) >= half or p.y > SIZE):
		_chase(false)
		body.collision_layer = 1
