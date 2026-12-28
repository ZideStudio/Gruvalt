class_name GasTrial
extends RoomTrial
## « Fuite de gaz » : dans un noir, des vannes (GasValve) apparaissent le long des murs et au sol ; chacune siffle en
## boucle (on les trouve à l'oreille) et amasse sa nappe de gaz, puis la brume jaune-vert envahit lentement la salle
## (ArtStyle.haze, sans volumétrie, fondue peu à peu sur RAMP secondes). On les ferme en les tenant et en décrivant des
## cercles avec la vue autour du volant, dans son sens (flèches courbes au survol).
## La jauge du grand écran monte au même rythme tant qu'une vanne reste ouverte (pleine en fill secondes : une course
## contre la montre), et la brume s'épaissit avec elle. Une vanne lâchée à moitié se dévisse (unwind). Toutes fermées : gagné ; jauge pleine : perdu. Niveau 3 : reopen vannes
## se rouvrent une fois, peu après leur fermeture. À la fin, le collecteur se rallume et aspire la brume, qui s'efface.

const HAZE := Color(0.42, 0.5, 0.12)
const RAMP := 20.0  # montée de la brume au départ (s) : d'abord les nappes autour des vannes
const DARK := 0.8  # noir de l'apparition des vannes (s)
const REOPEN := 6.0  # délai avant qu'une vanne marquée ne se rouvre (s)
const GAP := 6.0  # écart entre deux vannes (m)
const FLOOR_SHARE := 0.4  # part des vannes plantées dans le sol
const DOOR := 5.0  # rien devant la porte palière (demi-largeur, m)
const SUCK := 2.4  # la brume aspirée par le collecteur, à la fin (s ; avant le noir de la fin)
const WISPS := 28  # bouffées qui filent à sa gueule

var valves: Array[GasValve] = []
var gauge := 0.0
var _t := 0.0
var _reopen := {}  # vanne -> temps restant avant de se rouvrir
var _half := 10.0
var _thick := 0.0  # densité visée de la brume
var _k := 0.0  # part de la brume (ArtStyle.haze)


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "gas"
	dim = 0.35  # la brume a besoin de lumière pour se voir


func begin() -> void:
	_half = MineFloor.ROOM_HALF
	blackout(_spawn, DARK)


## Dans le noir : les vannes.
func _spawn() -> void:
	var marks := int(value("reopen"))
	for t in _spots(int(value("valves"))):
		var v := GasValve.new()
		add_child(v)
		v.transform = t
		v.close = value("close")
		v.unwind = value("unwind")
		v.reopen = valves.size() < marks
		v.build(w, share.rng)
		v.closed.connect(_on_closed.bind(v))
		valves.append(v)


## Places des vannes : le long des murs (assez loin de la porte palière), ou plantées dans le sol hors de la grille ;
## écartées les unes des autres, avec de la place devant pour s'y tenir (rien du mobilier).
func _spots(n: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var space := w.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	probe.shape = ball
	probe.collision_mask = 1
	var lim := _half - 3.0
	var tries := 0
	while out.size() < n and tries < 600:
		tries += 1
		var t: Transform3D
		if share.rng.randf() < FLOOR_SHARE:
			var p := Vector3(share.rng.randf_range(-lim, lim), 0.0, share.rng.randf_range(-lim, lim))
			if absf(p.x) < 4.0 and absf(p.z) < 4.0:
				continue  # la grille
			t = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), p)  # le volant regarde vers le haut
		else:
			var side := share.rng.randi() % 4
			var into: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD][side]  # vers l'intérieur
			var along := share.rng.randf_range(-lim, lim)
			var p: Vector3 = -into * (_half - 0.03) + Vector3.UP * share.rng.randf_range(0.6, 1.5)
			if side < 2:
				p.z = along
			else:
				p.x = along
				if side == 2 and absf(along) < DOOR:
					continue  # la porte palière (mur de la gaine, z = -r : l'intérieur est vers +z)
			t = Transform3D(Basis.looking_at(-into, Vector3.UP), p)
		if out.any(func(o: Transform3D) -> bool: return o.origin.distance_to(t.origin) < GAP):
			continue
		var clear := true
		for d in [0.55, 1.4]:  # le volant, puis la place du joueur devant lui
			probe.transform = Transform3D(Basis(), w.level.to_global(t.origin + t.basis.z * d + Vector3.UP * (0.5 if d > 1.0 else 0.0)))
			if not space.intersect_shape(probe, 1).is_empty():
				clear = false
		if clear:
			out.append(t)
	return out


## Classement (TrialScore) : réussie, le temps mis ; ratée, les vannes fermées.
func result() -> Vector2:
	return Vector2(play_time, 0.0) if won else Vector2(valves.filter(func(v: GasValve) -> bool: return v.shut).size(), 0.0)


func _on_closed(v: GasValve) -> void:
	if v.reopen:
		_reopen[v] = REOPEN


func play(delta: float) -> void:
	_t += delta
	for v in _reopen.keys():
		_reopen[v] -= delta
		if _reopen[v] <= 0.0:
			_reopen.erase(v)
			v.burst()
	var open := valves.filter(func(v: GasValve) -> bool: return not v.shut).size()
	if open > 0:
		gauge += delta / value("fill")
	_thick = 3.0 / value("fog") * (0.75 + 0.5 * gauge)  # visibilité de fog mètres, qui baisse avec la jauge
	_k = pow(minf(_t / RAMP, 1.0), 1.6)  # elle vient peu à peu : rien d'abord, puis les nappes, puis toute la salle
	ArtStyle.haze(w, HAZE, _thick, _k)
	if valves.is_empty():
		return  # pas encore apparues (noir)
	if open == 0 and _reopen.is_empty():
		end(true)
		return
	if gauge >= 1.0:
		end(false)
		return
	var bg := SCREEN_RED if gauge > 0.75 and fmod(_t, 0.5) < 0.25 else SCREEN_ORANGE
	var sub := tr("TRIAL_GAS_VALVES") % [valves.size() - open, valves.size()]
	screen(tr("TRIAL_GAS_GAUGE") % int(gauge * 100.0), bg, WHITE, false, sub)


## Fin : les vannes se taisent ; le collecteur se rallume et aspire la brume, qui s'efface peu à peu ; les vannes
## disparaissent dans le noir de la fin.
func stop() -> void:
	for v in valves:
		v.hush()
	if exiting:
		return
	_reopen.clear()
	if _k > 0.0:
		_suck()
	undo_at_end(_clear)


func _suck() -> void:
	venue.collectors(true)
	create_tween().tween_method(func(k: float) -> void: ArtStyle.haze(w, HAZE, _thick, k), _k, 0.0, SUCK) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not is_instance_valid(w.collector):
		return
	var mouth := w.collector.mouth()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.6
	quad.material = GasValve.puff_material()
	for i in WISPS:  # des bouffées de partout, qui filent à la gueule en rapetissant
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = w.level.to_global(Vector3(randf_range(-_half, _half) * 0.8, randf_range(0.4, 2.6), randf_range(-_half, _half) * 0.8))
		mi.scale = Vector3.ONE * randf_range(0.7, 1.4) * _k
		var t := mi.create_tween().set_parallel()
		var go := randf_range(0.4, 1.0) * SUCK
		t.tween_property(mi, "global_position", mouth, go).set_delay(SUCK - go).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(mi, "scale", Vector3.ONE * 0.1, go).set_delay(SUCK - go).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.chain().tween_callback(mi.queue_free)


func _clear() -> void:
	ArtStyle.haze(w, HAZE, 0.0)
	for v in valves:
		v.queue_free()
	valves.clear()


func _exit_tree() -> void:
	ArtStyle.haze(w, HAZE, 0.0)
	super()
