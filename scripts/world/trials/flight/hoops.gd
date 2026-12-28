class_name Hoops
extends Node3D
## Cerceaux du Roombot volant : un parcours tracé, une boucle souple autour du milieu de la salle (ovale un peu
## bosselé, qui monte et descend en vagues), loin des murs, du sol, du plafond et de l'extracteur ; les cerceaux s'y
## suivent à pas réguliers, chacun tourné dans le sens de la route (penché dans les montées), depuis le point le plus
## proche du joueur. Un seul allumé à la fois : on passe de l'un au suivant sans chercher. Leur bord est solide (on ne
## passe pas au travers, on glisse dessus). La longueur du parcours fixe le temps de l'épreuve. Au niveau 3, une part
## des cerceaux oscille de haut en bas. Niveaux 2 et 3 (ahead) : seuls les prochains cerceaux se voient (et se heurtent),
## le suivant surgit quand on passe le précédent. Coordonnées de l'étage.

const TUBE := 0.14
const BOB := 0.9  # oscillation des cerceaux mobiles (m)
const WALL := 4.5  # loin des murs et du mobilier
const SPAN := Vector2(0.45, 0.7)  # demi-axes de la boucle, en part de l'espace libre
const FLOOR_GAP := 1.0  # sous le cerceau, au-dessus du sol (m ; oscillation en plus)
const CEIL_GAP := 1.4  # au-dessus du cerceau, sous le plafond (m)
const SAMPLES := 240  # points de la boucle (longueurs)
const RIM := 24  # pièces de collision du bord
const GREEN := Color(0.3, 1.0, 0.4)
const STEEL := Color(0.36, 0.38, 0.42)
const POP := 0.25  # un cerceau qui surgit grandit jusqu'à sa taille (s)

var w: MineFloor
var rings: Array[StaticBody3D] = []
var meshes: Array[MeshInstance3D] = []
var normals: Array[Vector3] = []
var bases: Array[Vector3] = []
var order: Array[int] = []  # cerceaux à traverser, dans l'ordre
var radius := 1.2
var ahead := 0  # cerceaux visibles à la fois, à partir de l'allumé (0 : tous) ; à fixer avant build
var _phase := {}  # cerceau mobile -> phase de son oscillation
var _lit := -1
var _glow: OmniLight3D
var _t := 0.0
var _rng: RandomNumberGenerator  # le hasard de l'épreuve : le même parcours chez tous en épreuve commune


func build(world: MineFloor, half: float, count: int, r: float, moving: float, start: Vector3,
		rng: RandomNumberGenerator) -> void:
	w = world
	_rng = rng
	radius = r
	var loop := _loop(half - WALL, BOB if moving > 0.0 else 0.0)
	var at := 0  # point de la boucle le plus proche du joueur : la route part de là
	for i in loop.size():
		if _flat(loop[i], start) < _flat(loop[at], start):
			at = i
	var lengths := PackedFloat32Array([0.0])
	for i in loop.size():
		lengths.append(lengths[i] + loop[i].distance_to(loop[(i + 1) % loop.size()]))
	var total := lengths[loop.size()]
	var step := total / maxf(count, 1)
	var torus := TorusMesh.new()
	torus.inner_radius = r - TUBE
	torus.outer_radius = r + TUBE
	torus.rings = 48
	torus.ring_segments = 10
	var n := loop.size()
	for k in count:
		var goal := fmod(lengths[at] + step * (k + 0.6), total)  # le premier un peu devant le joueur
		var j := 0
		while j < n - 1 and lengths[j + 1] <= goal:
			j += 1
		var p := loop[j]
		var tangent := (loop[(j + 1) % n] - loop[(j - 1 + n) % n]).normalized()
		_hoop(p, tangent, torus)
		if _rng.randf() < moving:
			_phase[k] = _rng.randf() * TAU
		order.append(k)
		if ahead > 0:
			_show(k, false)
	_glow = OmniLight3D.new()
	_glow.light_color = GREEN
	_glow.light_energy = 1.6
	_glow.omni_range = 6.0
	_glow.light_volumetric_fog_energy = 0.0
	_glow.light_cull_mask = MineFloor.ROOM_LIGHTS
	add_child(_glow)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## La boucle : un ovale tourné au hasard, bosselé, parcouru dans un sens au hasard, en vagues de hauteur qui laissent
## la place d'un cerceau sous le plafond et au-dessus du sol.
func _loop(room: float, bob: float) -> PackedVector3Array:
	var a := room * _rng.randf_range(SPAN.x, SPAN.y)
	var b := room * _rng.randf_range(SPAN.x, SPAN.y)
	var spin := _rng.randf() * TAU
	var bump := _rng.randf() * TAU
	var waves := 1 + _rng.randi() % 2
	var wave := _rng.randf() * TAU
	var low := radius + FLOOR_GAP + bob
	var high := MineFloor.HEIGHT - radius - CEIL_GAP - bob
	var dir := 1.0 if _rng.randf() < 0.5 else -1.0
	var out := PackedVector3Array()
	for i in SAMPLES:
		var u := dir * TAU * i / SAMPLES
		var s := 1.0 + 0.12 * sin(2.0 * u + bump)
		var flat := Vector2(cos(u) * a, sin(u) * b).rotated(spin) * s
		var y := lerpf(low, high, 0.5 + 0.5 * sin(waves * u + wave))
		out.append(Vector3(flat.x, y, flat.y))
	return out


## Un cerceau en p, traversé dans le sens tangent : le tore, et son bord solide (des capsules tout autour).
func _hoop(p: Vector3, tangent: Vector3, torus: TorusMesh) -> void:
	var side := Vector3.UP.cross(tangent)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.basis = Basis(side, tangent, side.cross(tangent).normalized())  # l'axe du tore (y) suit la route
	body.position = p
	add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = torus
	mi.material_override = w.material(STEEL)
	body.add_child(mi)
	var chord := 2.0 * radius * sin(PI / RIM)
	for k in RIM:
		var a := (k + 0.5) * TAU / RIM
		var out := Vector3(cos(a), 0.0, sin(a))
		var along := Vector3(-sin(a), 0.0, cos(a))
		var cap := CapsuleShape3D.new()
		cap.radius = TUBE
		cap.height = chord + TUBE * 2.0
		var col := CollisionShape3D.new()
		col.shape = cap
		col.basis = Basis(out, along, out.cross(along))
		col.position = out * radius
		body.add_child(col)
	rings.append(body)
	meshes.append(mi)
	bases.append(p)
	normals.append(tangent)


## Longueur du parcours (m), depuis start.
func path(start: Vector3) -> float:
	var d := 0.0
	var from := start
	for i in order:
		d += bases[i].distance_to(from)
		from = bases[i]
	return d


func center(i: int) -> Vector3:
	return bases[i] + Vector3.UP * BOB * sin(_t * 1.3 + _phase[i]) if _phase.has(i) else bases[i]


## Allume le cerceau i (-1 : aucun).
func light(i: int) -> void:
	if _lit >= 0:
		meshes[_lit].material_override = w.material(STEEL)
	_lit = i
	_glow.visible = i >= 0
	if i >= 0:
		meshes[i].material_override = w.material(GREEN, true)
	if ahead > 0 and i >= 0:
		var at := order.find(i)
		for n in order.size():
			_show(order[n], n >= at and n < at + ahead)


## Montre ou cache le cerceau k (son bord ne heurte plus rien caché) ; celui qui apparaît surgit en grandissant.
func _show(k: int, on: bool) -> void:
	var body := rings[k]
	if body.visible == on and body.is_inside_tree():
		return
	body.visible = on
	body.collision_layer = 1 if on else 0
	if not on or not body.is_inside_tree():
		return
	meshes[k].scale = Vector3.ONE * 0.05
	meshes[k].create_tween().tween_property(meshes[k], "scale", Vector3.ONE, POP) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	w.sfx.at("beep", global_transform * center(k), -8.0)


## Le segment de a à b (centre du joueur, d'une image à l'autre) traverse-t-il le disque du cerceau i ?
func crossed(i: int, a: Vector3, b: Vector3) -> bool:
	var c := center(i)
	var da := (a - c).dot(normals[i])
	var db := (b - c).dot(normals[i])
	if da * db > 0.0 or is_equal_approx(da, db):
		return false
	var q := a + (b - a) * (da / (da - db))
	return q.distance_to(c) < radius - TUBE * 0.5


func _process(delta: float) -> void:
	_t += delta
	for i in _phase:
		rings[i].position = center(i)
	if _lit >= 0:
		_glow.position = center(_lit)
