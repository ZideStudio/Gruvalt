class_name PressureTrial
extends RoomTrial
## « Plaque de pression » : salle noire, contrôles mélangés (chaque touche de déplacement donne une autre direction,
## tirée au hasard ; pas la caméra : Player.inverted). D'abord, dans le noir, le joueur est posé au milieu de la
## salle, face au grand écran (TrialRoom.place) ; une plaque dorée s'allume au sol, loin de là (trials.pressure : entre
## away et far mètres si possible), sous un faisceau qui la montre de partout ; y poser les pieds avant la fin du
## décompte. Le temps se mesure à la distance : react secondes pour se repérer, puis pace m/s, moins vite qu'à pied (on
## s'égare d'abord). En rounds manches : chaque plaque enfoncée bascule la vue (Player.flip : tête en bas, puis à
## l'endroit à la suivante, FLIP s, décompte suspendu), puis la plaque suivante s'allume plus loin, touches remélangées ;
## le temps qui restait se garde. Épreuve commune synchrone : mêmes touches, mêmes plaques et même départ pour tous.

const SIZE := 1.6  # côté de la plaque (m)
const GOLD := Color(1.0, 0.72, 0.18)
const SCREEN_PURPLE := Color(0.3, 0.06, 0.42)
const FEET := 0.4  # au-delà de cette hauteur, le joueur n'est pas dessus (saut, bloc)
const WALL := 2.5  # marge aux murs et au mobilier qui les longe (m)
const LANDING := 4.0  # ni devant la porte palière (m)
const GRID := 1.5  # ni sur la grille, ni à moins de ça de ses bords (m)
const CLEAR := Vector3(SIZE + 0.6, 1.6, SIZE + 0.6)  # rien de solide au-dessus de la plaque
const PULSE := 5.0  # pulsation de la plaque, de sa lampe et du faisceau (rad/s)
const FLIP := 0.8  # la vue bascule, entre deux plaques (s)

static var _beam_shader: Shader

var spot := Vector3.ZERO  # centre de la plaque (coordonnées de l'étage)
var left := 0.0
var reached := 0  # plaques enfoncées
var _second := -1
var _flipping := 0.0  # bascule en cours (s restantes) : décompte suspendu
var _flipped := 0.0  # s passées à basculer, hors du temps classé
var _plate: Node3D  # plaque allumée
var _tw: Tween  # bascule de la vue en cours (sur le joueur)
var _top: MeshInstance3D  # dessus doré, qui s'enfonce
var _gold: StandardMaterial3D  # le sien : il pulse
var _lamp: OmniLight3D
var _beam: MeshInstance3D
var _beam_mat: ShaderMaterial


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "pressure"
	dim = 0.0  # noir complet : la plaque et son faisceau luisent seuls


func begin() -> void:
	spot = _pick(Vector3.ZERO)
	left = _span(Vector3.ZERO)
	venue.place(Vector3.ZERO, _go)


## Temps donné pour aller de from à la plaque : se repérer, puis la distance à pace m/s.
func _span(from: Vector3) -> float:
	return value("react") + Vector2(spot.x - from.x, spot.z - from.z).length() / value("pace")


## Joueur au milieu, lumière revenue : la plaque s'allume, les touches se mélangent, le décompte part.
func _go() -> void:
	_build()
	w.player.inverted = scramble()


## Directions des touches de Player.MOVES, mélangées : aucune ne garde la sienne.
func scramble() -> Array:
	var dirs := Player.STEPS.duplicate()
	while range(dirs.size()).any(func(k): return dirs[k] == Player.STEPS[k]):
		share.mix(dirs)
	return dirs


## Emplacement libre (rien de solide au-dessus : mobilier, blocs, cabine), hors de la grille et de la porte palière,
## entre away et far mètres de me si possible ; sinon le plus loin possible. Toutes les places mélangées d'abord, puis
## filtrées : la grille (taille selon l'étage) ne change pas le tirage des autres.
func _pick(me: Vector3) -> Vector3:
	var n := Economy.grid_size(w.level_floor)
	var room := MineFloor.ROOM_HALF
	var grid := n * MineFloor.CELL / 2.0 + GRID
	var near := value("away")
	var far := value("far")
	var spots := []  # [distance, point]
	var m := floori(room - WALL)
	for i in range(-m, m + 1):
		for j in range(-m, m + 1):
			var p := Vector3(i, 0, j)
			spots.append([Vector2(p.x - me.x, p.z - me.z).length(), p])
	share.mix(spots)
	spots = spots.filter(func(s): return not ((absf(s[1].x) < grid and absf(s[1].z) < grid) \
		or (absf(s[1].x) < LANDING and s[1].z < -room + LANDING)))
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = CLEAR
	q.shape = shape
	q.collision_mask = 1
	for s in spots:
		if s[0] >= near and s[0] <= far and _free(q, s[1]):
			return s[1]
	spots.sort_custom(func(a, b): return a[0] > b[0])
	for s in spots:
		if _free(q, s[1]):
			return s[1]
	return Vector3(0, 0, room / 2.0)


## Classement (TrialScore) : réussie, le temps mis (sans le noir du départ ni les bascules) ; ratée, les plaques
## enfoncées, puis la distance qui restait jusqu'à la suivante.
func result() -> Vector2:
	if won:
		return Vector2(maxf(play_time - TrialRoom.PLACE - _flipped, 0.0), 0.0)
	var me := to_local(w.player.global_position)
	return Vector2(reached, Vector2(spot.x - me.x, spot.z - me.z).length())


func _free(q: PhysicsShapeQueryParameters3D, p: Vector3) -> bool:
	q.transform = Transform3D(Basis(), to_global(p + Vector3.UP * (CLEAR.y / 2.0 + 0.1)))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Socle sombre, dessus doré lumineux, lampe dorée et faisceau jusqu'au plafond. Sans collision : on marche dessus.
func _build() -> void:
	if is_instance_valid(_plate):
		_plate.queue_free()
	var plate := Node3D.new()
	_plate = plate
	plate.position = spot
	plate.rotation.y = share.rng.randf_range(-0.08, 0.08)
	add_child(plate)
	var base := MeshInstance3D.new()
	base.mesh = Shapes.box(Vector3(SIZE + 0.24, 0.05, SIZE + 0.24))
	base.material_override = w.material(Color(0.13, 0.11, 0.08))
	base.position.y = 0.025
	plate.add_child(base)
	_gold = w.material(GOLD, true).duplicate()
	_top = MeshInstance3D.new()
	_top.mesh = Shapes.box(Vector3(SIZE, 0.06, SIZE))
	_top.material_override = _gold
	_top.position.y = 0.06
	plate.add_child(_top)
	_lamp = OmniLight3D.new()
	_lamp.light_color = GOLD
	_lamp.omni_range = 5.0
	_lamp.light_volumetric_fog_energy = 0.0
	_lamp.position.y = 1.0
	plate.add_child(_lamp)
	if _beam_shader == null:
		_beam_shader = Shader.new()
		_beam_shader.code = ArtShaders.BEAM
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = _beam_shader
	_beam_mat.set_shader_parameter("tint", GOLD)
	_beam_mat.set_shader_parameter("height", MineFloor.HEIGHT)
	var cyl := CylinderMesh.new()
	cyl.top_radius = SIZE * 0.42
	cyl.bottom_radius = SIZE * 0.56
	cyl.height = MineFloor.HEIGHT
	cyl.radial_segments = 24
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	_beam = MeshInstance3D.new()
	_beam.mesh = cyl
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position.y = MineFloor.HEIGHT / 2.0
	plate.add_child(_beam)


func play(delta: float) -> void:
	if _gold == null:  # encore dans le noir du départ
		return
	if _flipping > 0.0:
		_flipping -= delta
		_flipped += delta
		if _flipping <= 0.0:
			_next_plate()
		return
	left -= delta
	var k := 0.5 + 0.5 * sin(t * PULSE)
	_gold.emission_energy_multiplier = 1.2 + k * 1.4
	_lamp.light_energy = 1.4 + k * 1.2
	_beam_mat.set_shader_parameter("strength", 0.3 + k * 0.25)
	var count := tr("TRIAL_PRESSURE_ROUND") % [reached + 1, int(value("rounds"))]
	screen(str(ceili(maxf(left, 0.0))), SCREEN_PURPLE, WHITE, false, tr("TRIAL_PRESSURE") + "\n" + count + "  ·  " + tr("TRIAL_INVERTED"))
	if ceili(left) != _second:
		_second = ceili(left)
		BoardAlert.pulse(w.board)
	if _on_plate():
		_top.create_tween().tween_property(_top, "position:y", 0.03, 0.12)
		w.sfx.at("land", to_global(spot), -6.0)
		reached += 1
		if reached >= int(value("rounds")):
			end(true)
		else:
			_turn()
	elif left <= 0.0:
		end(false)


## Plaque enfoncée, d'autres à venir : elle s'éteint et la vue bascule (tête en bas, ou à l'endroit).
func _turn() -> void:
	_beam.visible = false
	_lamp.visible = false
	_gold.emission_energy_multiplier = 0.4
	_flipping = FLIP
	_roll(PI if reached % 2 == 1 else 0.0)


## Plaque suivante, tirée depuis celle-ci (graine commune : la même pour tous), touches remélangées ; le temps qui
## restait s'ajoute au sien.
func _next_plate() -> void:
	var from := spot
	spot = _pick(from)
	left += _span(from)
	_build()
	w.player.inverted = scramble()


## La vue tourne jusqu'au roulis to (Player.flip), sur le joueur : la tween survit à l'épreuve.
func _roll(to: float) -> void:
	var p := w.player
	if _tw:
		_tw.kill()
	_tw = p.create_tween()
	_tw.tween_property(p, "flip", to, FLIP).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)


## Les pieds du joueur sur la plaque (le bord de la semelle suffit).
func _on_plate() -> bool:
	var p := to_local(w.player.global_position) - spot
	var half := SIZE / 2.0 + 0.2
	return p.y < FEET and absf(p.x) < half and absf(p.z) < half


## Contrôles rendus ; la plaque reste allumée si on l'a enfoncée, sinon elle s'éteint.
func stop() -> void:
	w.player.inverted = []
	if exiting:
		if _tw:
			_tw.kill()
		w.player.flip = 0.0
	elif w.player.flip != 0.0:
		_roll(0.0)  # vue remise à l'endroit
	if _gold == null:  # gagné à la console avant d'avoir commencé
		return
	_beam.visible = false
	_gold.emission_energy_multiplier = 2.0 if won else 0.15
	_lamp.light_energy = 1.6
	_lamp.visible = won
