class_name BonusSweep
extends Node
## Bonus « Grande aspiration » (Bonuses) : toutes les pépites au sol de la salle sautent vers la gueule du collecteur, par
## petits lots (balance.json, batch par frame physique) ; devant elle, il les prend comme d'habitude. Un seul élan chacune,
## en cloche au-dessus des blocs ; celle qui a manqué son saut repart au tour suivant.

const SCAN := 300  # pépites regardées au plus par frame physique : jamais tout le pool
const AGAIN := 150  # frames physiques avant qu'une même pépite reparte
const NEAR := 2.2  # m de la gueule : le collecteur s'en charge
const LAND := 0.9  # m devant la gueule où elles retombent
const SPREAD := 0.35  # dispersion à l'arrivée (m)

var b: Bonuses
var _at := 0
var _thrown := {}  # place dans le pool -> frame de son dernier saut


func _init(bonuses: Bonuses) -> void:
	b = bonuses


func _physics_process(_delta: float) -> void:
	if not b.on("sweep"):
		_thrown.clear()
		return
	var w := b.w
	var c := w.collector
	if not is_instance_valid(c) or not c.powered or w.pool.is_empty():
		return
	var to := c.mouth() + c.global_basis.z.normalized() * LAND
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var top := 1.0  # sommet du saut, au-dessus de la plus haute pile encore debout
	for i in w.blocks.field.cells.size():
		top = maxf(top, w.blocks.field.cells[i].size() * MineFloor.CELL + 0.6)
	var frame := Engine.get_physics_frames()
	var go := int(Bonuses.cfg("sweep").batch)
	for k in mini(SCAN, w.pool.size()):
		_at = (_at + 1) % w.pool.size()
		var f := w.pool[_at]
		if not f.active or f.collision_layer == 0 or f in w.player.held or frame - int(_thrown.get(_at, -AGAIN)) < AGAIN:
			continue
		var from := f.global_position
		if from.distance_to(to) < NEAR or w.elevator.in_cabin(from):
			continue
		_thrown[_at] = frame
		var way := to - from + Vector3(randf_range(-SPREAD, SPREAD), 0.0, randf_range(-SPREAD, SPREAD))
		var time := maxf(Vector2(way.x, way.z).length() / float(Bonuses.cfg("sweep").power), sqrt(8.0 * top / g))
		f.fling(way / time + Vector3.UP * g * time / 2.0, [])
		go -= 1
		if go <= 0:
			return
