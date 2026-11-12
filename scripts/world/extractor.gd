class_name Extractor
extends Node3D
## Extracteur au plafond, au-dessus de la grille : un caisson d'acier où les blocs attendent, cachés. À chaque
## largage, les gyrophares s'allument, le caisson tressaute, les deux trappes s'ouvrent comme des portes de
## soute et crachent les blocs dans un nuage de poussière, puis se referment. Origine = bas du caisson. Au-dessus
## d'un boss, il est énorme (un quart de la largeur de la salle, plus profond) : il lâchera un bloc géant. Pendant un
## événement (alarm), ses gyrophares tournent sans arrêt et leurs faisceaux balaient la salle éteinte.

const DEPTH := 1.4  # hauteur du caisson sous le plafond
const MOUTH_Y := MineFloor.HEIGHT - DEPTH  # bas du caisson, en coordonnées de l'étage
const OPEN := 0.35  # de l'alerte aux trappes grandes ouvertes : les blocs partent à ce moment (s)
const FALL := 0.9  # chute d'un bloc jusqu'au sol (s)
const SWING := 1.75  # ouverture des trappes (rad, un peu plus que la verticale)
const WALL := 0.12
const BAND := 0.3  # bandeau jaune et noir au bas du caisson
const BOSS_SHARE := 0.25  # part de la largeur de la salle couverte par l'extracteur d'un boss
const BOSS_DEPTH := 1.75
const SWEEP := 4.5  # rotation des faisceaux des gyrophares (rad/s)
const BEACON := Color(1, 0.45, 0.05)
const FLAP_DB := Vector2(-14.0, 0.0)  # trappes qui s'ouvrent et se ferment : au-dessus d'une grille, d'un boss
const FLAP_SHUT := 1.39  # du largage au claquement des trappes refermées (suit le tween de spit), hors hold (s)
const CLOSE_HIT := 1.15  # coup de la fermeture dans son son (le son d'ouverture à l'envers)

var w: MineFloor
var body := Node3D.new()  # tout le caisson, qui tressaute
var flaps: Array[Node3D] = []  # charnières des trappes (±x)
var beacons: Array[OmniLight3D] = []
var beacon_mat := StandardMaterial3D.new()
var sweeps: Array[Node3D] = []  # pivots des faisceaux tournants des gyrophares (événement)
var spot := SpotLight3D.new()  # éclaire la grille ; éteint pendant un événement
var half := 0.0
var depth := DEPTH
var giant := false  # au-dessus d'un boss
var _alarm := 0.0
var _event := false
var _spin := 0.0
var _tween: Tween


## Demi-largeur intérieure du caisson de l'étage f (grille n×n, salle de demi-côté r).
static func reach(f: int, n: int, r: float) -> float:
	return r * BOSS_SHARE if Economy.is_boss(f) else n * MineFloor.CELL / 2.0 + 0.25


func setup(world: MineFloor, half_size: float, boss := false) -> void:
	w = world
	giant = boss
	depth = BOSS_DEPTH if boss else DEPTH
	position.y = MineFloor.HEIGHT - depth
	add_child(body)
	half = half_size
	var steel := w.surface("iron", Color(0.22, 0.22, 0.24))
	var outer := half + WALL
	for s in [-1, 1]:
		w.box(body, Vector3(WALL, depth, outer * 2), Vector3(s * (half + WALL / 2), depth / 2, 0), steel)
		w.box(body, Vector3(half * 2, depth, WALL), Vector3(0, depth / 2, s * (half + WALL / 2)), steel)
	_hazard_band(outer)
	_ribs(outer, steel)
	for s in [-1, 1]:
		_flap(s)
	_beacons(outer)
	# Projecteur qui éclaire la grille, sous les trappes.
	spot.position.y = -0.2
	spot.rotation.x = -PI / 2
	spot.spot_range = position.y + 2
	spot.spot_angle = 65 if boss else 55
	spot.light_energy = 7 if boss else 5
	spot.light_cull_mask = MineFloor.ROOM_LIGHTS
	add_child(spot)
	# Dedans, rien qu'un vide noir (sans lumière ambiante) : trappes ouvertes, on ne voit pas le plafond, et les
	# blocs en sortent.
	_mesh(Vector3(half * 2 - 0.02, depth - 0.15, half * 2 - 0.02), Vector3(0, (depth + 0.15) / 2, 0), w.material(Color.BLACK, false, true))
	if w.rival.is_empty():  # pas d'ombre dans une salle voisine
		w.look.shadow(spot)


## Bandeau jaune autour du bas, rayé de noir en biais (rayures en MultiMesh, une seule passe de dessin).
func _hazard_band(outer: float) -> void:
	var yellow := w.material(Color(0.85, 0.65, 0.1))
	var stripes := []
	for s in [-1, 1]:
		_mesh(Vector3(0.02, BAND, outer * 2), Vector3(s * (outer + 0.01), BAND / 2, 0), yellow)
		_mesh(Vector3(outer * 2, BAND, 0.02), Vector3(0, BAND / 2, s * (outer + 0.01)), yellow)
		var count := int(outer * 2 / 0.4)
		for k in count:
			var along := -outer + (k + 0.5) * outer * 2 / count
			stripes.append(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(s * (outer + 0.025), BAND / 2, along)))
			stripes.append(Transform3D(Basis(Vector3.BACK, 0.5) * Basis(Vector3.UP, PI / 2), Vector3(along, BAND / 2, s * (outer + 0.025))))
	_multimesh(stripes, Shapes.rounded_box(Vector3(0.012, BAND * 0.95, 0.12)), w.material(Color(0.06, 0.06, 0.06)))


## Nervures verticales de renfort, un peu de travers (le caisson a vécu).
func _ribs(outer: float, steel: Material) -> void:
	var ribs := []
	var count := maxi(2, int(outer * 2 / 1.5))
	for s in [-1, 1]:
		for k in count + 1:
			var along := -outer + k * outer * 2 / count
			var tilt := Basis(Vector3.BACK, w.rng.randf_range(-0.02, 0.02))
			ribs.append(Transform3D(tilt, Vector3(s * (outer + 0.04), BAND + (depth - BAND) / 2, along)))
			ribs.append(Transform3D(tilt * Basis(Vector3.UP, PI / 2), Vector3(along, BAND + (depth - BAND) / 2, s * (outer + 0.04))))
	_multimesh(ribs, Shapes.rounded_box(Vector3(0.08, depth - BAND, 0.1)), steel)


## Trappe côté s : charnière au bord du caisson, le battant couvre la moitié de l'ouverture.
func _flap(s: int) -> void:
	var hinge := Node3D.new()
	hinge.position.x = s * half
	body.add_child(hinge)
	var plate := w.surface("plate", Color(0.3, 0.3, 0.32))
	_mesh(Vector3(half, 0.06, half * 2), Vector3(-s * half / 2, -0.03, 0), plate, hinge)
	for k in maxi(2, int(half * 2 / 1.2)):  # traverses sous le battant
		var z := -half + (k + 0.5) * half * 2 / maxi(2, int(half * 2 / 1.2))
		_mesh(Vector3(half * 0.9, 0.05, 0.08), Vector3(-s * half / 2, -0.085, z), plate, hinge)
	flaps.append(hinge)


func _beacons(outer: float) -> void:
	beacon_mat.albedo_color = BEACON
	beacon_mat.emission_enabled = true
	beacon_mat.emission = beacon_mat.albedo_color
	beacon_mat.emission_energy_multiplier = 0.2
	for s in [-1, 1]:
		var dome := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.1
		cm.bottom_radius = 0.12
		cm.height = 0.16
		dome.mesh = cm
		dome.material_override = beacon_mat
		dome.position = Vector3(s * (outer - 0.15), -0.08, s * (outer - 0.15))
		body.add_child(dome)
		var l := OmniLight3D.new()
		l.light_color = beacon_mat.albedo_color
		l.omni_range = 7
		l.light_energy = 0
		l.visible = false  # éteinte : cachée, sinon elle compte quand même dans l'éclairage
		l.light_cull_mask = MineFloor.ROOM_LIGHTS
		l.position = dome.position + Vector3.DOWN * 0.2
		body.add_child(l)
		beacons.append(l)
		var pivot := Node3D.new()  # faisceau de gyrophare : un projecteur vers le mur, un peu plongeant, qui tourne
		pivot.position = l.position
		pivot.visible = false
		body.add_child(pivot)
		var beam := SpotLight3D.new()
		beam.rotation.x = -0.3
		beam.spot_range = MineFloor.room_half(Economy.grid_size(w.level_floor)) * 1.2
		beam.spot_angle = 18.0
		beam.light_energy = 7.0
		beam.light_color = BEACON
		beam.light_volumetric_fog_energy = 0.0
		beam.light_cull_mask = MineFloor.ROOM_LIGHTS
		pivot.add_child(beam)
		sweeps.append(pivot)


## Événement (on) : gyrophares allumés en continu, faisceaux qui balaient la salle, projecteur de la grille éteint.
func alarm(on: bool) -> void:
	_event = on
	spot.visible = not on
	for p in sweeps:
		p.visible = on
	for l in beacons:
		l.visible = on
		l.light_energy = 1.5 if on else 0.0
	beacon_mat.emission_energy_multiplier = 4.0 if on else 0.2


## Largage : alerte, secousse, trappes ouvertes à OPEN, poussière, puis fermeture ; hold : trappes ouvertes plus
## longtemps (s), le temps que le bloc du boss y remonte.
func spit(hold := 0.0) -> void:
	_alarm = OPEN + FALL + 0.6 + hold
	w.sfx.at("beep", body.global_position, -16.0)  # bip discret du caisson, avec ses gyrophares
	# Trappes : le métal claque à l'ouverture ; à la fermeture, le même son à l'envers, son coup au claquement.
	var db := FLAP_DB.y if giant else FLAP_DB.x
	var s := create_tween()
	s.tween_interval(OPEN * 0.4)
	s.tween_callback(w.sfx.at.bind("flap_open", body.global_position, db, 0.05))
	s.tween_interval(FLAP_SHUT + hold - CLOSE_HIT - OPEN * 0.4)
	s.tween_callback(w.sfx.at.bind("flap_close", body.global_position, db, 0.05))
	if _tween:
		_tween.kill()
	_tween = create_tween()
	for k in 3:  # le caisson tressaute pendant l'alerte
		_tween.tween_property(body, "position:y", -0.05 if k % 2 == 0 else 0.0, OPEN * 0.4 / 3)
	_tween.tween_property(body, "position:y", 0.0, 0.01)
	_tween.set_parallel()
	for k in flaps.size():
		_tween.tween_property(flaps[k], "rotation:z", [-1, 1][k] * SWING, OPEN * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_callback(_puff)
	_tween.tween_property(body, "position:y", -0.12, 0.06)
	_tween.chain().tween_property(body, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_interval(FALL * 0.6 + hold)
	for k in flaps.size():
		var t := _tween.chain() if k == 0 else _tween
		t.tween_property(flaps[k], "rotation:z", 0.0, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _puff() -> void:
	for k in clampi(int(half), 2, 6):
		var p := Vector3(w.rng.randf_range(-half, half), -0.1, w.rng.randf_range(-half, half)) * Vector3(0.8, 1, 0.8)
		w.dust(to_global(p), Color(0.45, 0.44, 0.42))


func _process(delta: float) -> void:
	if _event:
		_spin += delta * SWEEP
		for k in sweeps.size():
			sweeps[k].rotation.y = _spin + k * PI
		return
	if _alarm <= 0.0:
		return
	_alarm -= delta
	var on := 0.0 if _alarm <= 0.0 else 0.5 + 0.5 * sin(_alarm * 22.0)
	for l in beacons:
		l.light_energy = on * 3.0
		l.visible = on > 0.0
	beacon_mat.emission_energy_multiplier = 0.2 + on * 4.0


func _mesh(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = body) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rounded_box(size)
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _multimesh(transforms: Array, mesh: Mesh, mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for k in transforms.size():
		mm.set_instance_transform(k, transforms[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	body.add_child(mmi)
	w.look.detail(mmi, 1)
