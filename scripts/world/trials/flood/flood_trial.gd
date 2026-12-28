class_name FloodTrial
extends RoomTrial
## « Inondation » : dans un noir, les petits extracteurs de « Pluie de blocs » couvrent le plafond (RainCeiling, mode
## keep) ; vague après vague (every), plusieurs à la fois lâchent des dalles de 2 × 2 blocs à pépites, annoncées comme à
## la pluie, qui s'empilent au centre de leur case : des piles séparées d'un mètre de vide. FloodZones choisit où : la
## pile du joueur ne monte jamais d'elle-même, une voisine plus haute l'attend toujours, et parfois (attack) une dalle
## vise sa pile. L'eau (FloodWater) monte des siphons jusqu'à peak mètres, y reste hold secondes, puis se vide : il faut
## sauter de pile en pile pour rester au sec. Une dalle qui tombe sur le joueur le soulève et le projette hors de la
## pile : à lui de s'être placé pour retomber sur une voisine. Les pieds dans l'eau plus de grace secondes : perdu
## (UnderWater : marche ralentie, vue troublée sous l'eau, jauge du temps qui reste). À la fin, l'eau se vide, les
## dalles s'effondrent et le plafond redevient lui-même dans le noir. Épreuve commune : le même plan pour tous
## (FloodZones.shared).

enum Water { WAIT, RISE, HOLD, DRAIN, DONE }

const DARK := 0.8  # noir de l'apparition du plafond (s)
const FIRST := 1.2  # avant la première vague (s)
const START := 4.0  # avant que l'eau ne monte (s)
const WARN := 1.4  # annonce d'une dalle (s)
const WET := 0.05  # l'eau couvre les chaussures au-delà (m)
const SLAB := 2.0  # côté d'une dalle (m)
const THROW := Vector2(4.5, 4.5)  # projection du joueur sous une dalle : à plat, vers le haut (m/s)
const FLOW_DB := -20.0  # l'eau qui coule, discrète
const END_DRAIN := 2.0  # vidange de la fin, si l'eau était encore là (s)
const SKIM := 0.06  # l'eau s'arrête juste sous le haut des piles : pas de scintillement entre les deux surfaces (m)

var ceiling: RainCeiling
var water := FloodWater.new()
var zones: FloodZones
var slabs: Array[StaticBody3D] = []
var stage := Water.WAIT
var left := 0.0
var _peak := 2.0
var _wave_in := DARK + FIRST
var _wet := 0.0
var _flow: AudioStreamPlayer3D
var _half := 10.0
var _from := 0.0  # hauteur de l'eau au début de la vidange
var _under: UnderWater


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "flood"
	dim = 0.3


func begin() -> void:
	_half = MineFloor.ROOM_HALF
	_peak = value("peak") - SKIM
	left = START
	add_child(water)
	water.setup(w, _half)  # sous le sol : ses shaders se compilent pendant le noir
	_under = UnderWater.new(w, water)
	add_child(_under)
	blackout(_spawn, DARK)


func _spawn() -> void:
	w.extractor.visible = false
	ceiling = RainCeiling.new()
	ceiling.keep = true
	add_child(ceiling)
	ceiling.setup(w, _half)
	ceiling.placed.connect(_placed)
	zones = FloodZones.new(w, ceiling, _peak)


func play(delta: float) -> void:
	var me := w.level.to_local(w.player.global_position)
	_wave_in -= delta
	if zones and _wave_in <= 0.0 and stage != Water.DRAIN:
		_wave_in = value("every")
		var picks := zones.shared(ceiling, share, int(value("zones")), value("attack")) if share.synced \
			else zones.wave(ceiling, ceiling.cell_at(me), me.y, water.level, int(value("zones")), value("attack"))
		for k in picks:
			ceiling.warn(k, WARN)
	_tide(delta)
	if stage == Water.DONE:
		end(true)
		return
	_wet = _wet + delta if water.level > me.y + WET else 0.0
	_under.breath = _wet / value("grace")
	if ceiling:
		ceiling.surface = water.level
	if _wet > value("grace"):
		_wet = 0.0  # en groupe, perdu : la jauge repart, il nage jusqu'à la fin
		if fail():
			return
	var sub := clock(left) if stage != Water.HOLD else tr("TRIAL_FLOOD_HOLD") + "  ·  " + clock(left)
	var bg := SCREEN_RED if _wet > 0.0 else SCREEN_BLUE
	screen(tr("TRIAL_FLOOD_LEVEL") % roundi(maxf(water.level, 0.0) * 100.0), bg, WHITE, false, sub)


## L'eau : attente, montée à rise m/s jusqu'au plus haut, tenue, vidange.
func _tide(delta: float) -> void:
	left -= delta
	match stage:
		Water.WAIT:
			if left <= 0.0:
				stage = Water.RISE
				_flow = w.sfx.loop("synth_water", w.player.global_position, FLOW_DB)
		Water.RISE:
			water.level = minf(water.level + value("rise") * delta, _peak)
			left = (_peak - water.level) / value("rise")
			if water.level >= _peak:
				stage = Water.HOLD
				left = value("hold")
		Water.HOLD:
			if left <= 0.0:
				stage = Water.DRAIN
				left = value("drain")
				_from = water.level
		Water.DRAIN:
			water.level = lerpf(FloodWater.BELOW, _from, clampf(left / value("drain"), 0.0, 1.0))
			if left <= 0.0:
				water.level = FloodWater.BELOW
				stage = Water.DONE
	if is_instance_valid(_flow):
		_flow.global_position = w.player.global_position


## Une dalle s'est posée : elle devient solide ; sous elle, le joueur est soulevé dessus puis projeté hors de la pile ;
## dans l'eau, ça éclabousse.
func _placed(k: int, b: Node3D) -> void:
	zones.placed(k)
	var body := StaticBody3D.new()
	body.position = b.position
	body.rotation = b.rotation
	b.get_parent().remove_child(b)
	b.position = Vector3.ZERO
	b.rotation = Vector3.ZERO
	body.add_child(b)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SLAB, MineFloor.CELL, SLAB)
	col.shape = box
	body.add_child(col)
	add_child(body)
	slabs.append(body)
	var top := body.position.y + MineFloor.CELL / 2.0
	var me := w.level.to_local(w.player.global_position)
	var reach := SLAB / 2.0 + w.player.motion.cap.radius
	var off := Vector3(me.x - body.position.x, 0.0, me.z - body.position.z)
	if absf(off.x) < reach and absf(off.z) < reach and me.y < top and me.y + w.player.motion.cap.height > top - MineFloor.CELL:
		w.player.global_position.y = w.level.to_global(Vector3(0.0, top + 0.02, 0.0)).y
		var away := off.normalized() if off.length() > 0.2 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		w.player.motion.knock(w.player, away * THROW.x + Vector3.UP * THROW.y)
		w.player.shake(0.5)
	if water.level > body.position.y - MineFloor.CELL / 2.0:
		water.impact(w.level.to_global(Vector3(body.position.x, water.level, body.position.z)))
	water.set_blocks(slabs.map(func(o: StaticBody3D) -> Vector3: return o.global_position))


## Fin : plus rien ne tombe, l'eau se vide, les dalles s'effondrent bloc par bloc, le plafond redevient lui-même dans
## le noir.
func stop() -> void:
	if _under:
		_under.breath = 0.0
	if ceiling:
		ceiling.calm()
	w.sfx.stop_loop(_flow)
	if exiting:
		return
	if water.is_inside_tree():
		var t := water.create_tween()
		t.tween_property(water, "level", FloodWater.BELOW, END_DRAIN if water.level > 0.0 else 0.01)
	var cubes: Array = []
	for s in slabs:
		if not is_instance_valid(s):
			continue
		for cube in s.get_child(0).get_children():  # chaque bloc, rattaché à l'épreuve à sa place, pour s'effondrer
			var g: Transform3D = cube.global_transform
			cube.get_parent().remove_child(cube)
			add_child(cube)
			cube.global_transform = g
			cubes.append(cube)
		s.queue_free()
	BlockDamage.crumble(w, cubes, 1.2)
	slabs.clear()
	undo_at_end(_clear)


func _clear() -> void:
	if ceiling:
		ceiling.queue_free()
		ceiling = null
	if is_instance_valid(w.extractor):
		w.extractor.visible = true


func _exit_tree() -> void:
	w.sfx.stop_loop(_flow)
	if is_instance_valid(w.extractor):
		w.extractor.visible = true
	super()
