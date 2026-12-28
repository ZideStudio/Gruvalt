class_name PressureTrial
extends RoomTrial
## « Plaque de pression » : salle noire, contrôles mélangés (chaque touche de déplacement donne une autre direction,
## tirée au hasard ; pas la caméra : Player.inverted). D'abord, dans le noir, le joueur est posé au milieu de la
## salle, face au grand écran (TrialRoom.place) ; une plaque dorée s'allume au sol, loin de là (trials.pressure : entre
## away et far mètres si possible), sous un faisceau qui la montre de partout ; y poser les pieds avant la fin du
## décompte. Le temps se mesure à la distance : react secondes pour se repérer, puis pace m/s, moins vite qu'à pied (on
## s'égare d'abord). Épreuve commune synchrone : mêmes touches, même plaque et même départ pour tous.

const SIZE := 1.6  # côté de la plaque (m)
const GOLD := Color(1.0, 0.72, 0.18)
const SCREEN_PURPLE := Color(0.3, 0.06, 0.42)
const FEET := 0.4  # au-delà de cette hauteur, le joueur n'est pas dessus (saut, bloc)
const WALL := 2.5  # marge aux murs et au mobilier qui les longe (m)
const LANDING := 4.0  # ni devant la porte palière (m)
const GRID := 1.5  # ni sur la grille, ni à moins de ça de ses bords (m)
const CLEAR := Vector3(SIZE + 0.6, 1.6, SIZE + 0.6)  # rien de solide au-dessus de la plaque
const PULSE := 5.0  # pulsation de la plaque, de sa lampe et du faisceau (rad/s)

static var _beam_shader: Shader

var spot := Vector3.ZERO  # centre de la plaque (coordonnées de l'étage)
var left := 0.0
var _second := -1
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
	left = value("react") + Vector2(spot.x, spot.z).length() / value("pace")
	venue.place(Vector3.ZERO, _go)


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


## Classement (TrialScore) : réussie, le temps mis (sans le noir du départ) ; ratée, la distance qui restait jusqu'à la plaque.
func result() -> Vector2:
	if won:
		return Vector2(maxf(play_time - TrialRoom.PLACE, 0.0), 0.0)
	var me := to_local(w.player.global_position)
	return Vector2(Vector2(spot.x - me.x, spot.z - me.z).length(), 0.0)


func _free(q: PhysicsShapeQueryParameters3D, p: Vector3) -> bool:
	q.transform = Transform3D(Basis(), to_global(p + Vector3.UP * (CLEAR.y / 2.0 + 0.1)))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Socle sombre, dessus doré lumineux, lampe dorée et faisceau jusqu'au plafond. Sans collision : on marche dessus.
func _build() -> void:
	var plate := Node3D.new()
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
	left -= delta
	var k := 0.5 + 0.5 * sin(t * PULSE)
	_gold.emission_energy_multiplier = 1.2 + k * 1.4
	_lamp.light_energy = 1.4 + k * 1.2
	_beam_mat.set_shader_parameter("strength", 0.3 + k * 0.25)
	screen(str(ceili(maxf(left, 0.0))), SCREEN_PURPLE, WHITE, false, tr("TRIAL_PRESSURE") + "\n" + tr("TRIAL_INVERTED"))
	if ceili(left) != _second:
		_second = ceili(left)
		BoardAlert.pulse(w.board)
	if _on_plate():
		_top.create_tween().tween_property(_top, "position:y", 0.03, 0.12)
		w.sfx.at("land", to_global(spot), -6.0)
		end(true)
	elif left <= 0.0:
		end(false)


## Les pieds du joueur sur la plaque (le bord de la semelle suffit).
func _on_plate() -> bool:
	var p := to_local(w.player.global_position) - spot
	var half := SIZE / 2.0 + 0.2
	return p.y < FEET and absf(p.x) < half and absf(p.z) < half


## Contrôles rendus ; la plaque reste allumée si on l'a enfoncée, sinon elle s'éteint.
func stop() -> void:
	w.player.inverted = []
	if _gold == null:  # gagné à la console avant d'avoir commencé
		return
	_beam.visible = false
	_gold.emission_energy_multiplier = 2.0 if won else 0.15
	_lamp.light_energy = 1.6
	_lamp.visible = won
