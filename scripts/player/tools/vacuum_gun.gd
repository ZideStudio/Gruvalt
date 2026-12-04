class_name VacuumGun
extends Node3D
## Aspirateur en main (l'« aspistolet » à l'écran) : corps ardoise à bande orange, réservoir vitré où l'on voit
## l'inventaire se remplir (une pépite pour chaque dixième de la capacité, à ses couleurs), jauge de LED sur la bande
## orange du flanc (remplissage de l'aspirateur et du sac à dos), buse cerclée de laiton qui s'évase, voyant vert qui s'allume en
## aspirant. Action secondaire maintenue : aspire les pépites du cône, autant qu'il reste de place (les plus proches ;
## les autres frémissent à peine) ; action principale : en expulse une tirée au hasard, de la buse vers le réticule,
## avec un petit recul, d'autant moins tombante que la portée d'envoi est grande. Seul moyen de le vider. Sons : moteur qui démarre, tourne en boucle, puis s'éteint (au
## relâchement ou sac plein) ; un « pop » par pépite expulsée, dans l'ordre (1 à POPS, puis de nouveau 1).

signal expelled(f: Fragment)  ## pépite qui sort de la buse (TargetsEvent la suit jusqu'aux cibles)

const CONE := 0.8  # cosinus du demi-angle d'aspiration (~37°)
const SLOTS := 10  # pépites visibles dans le réservoir, sac plein
const REST := Vector3(0.3, -0.3, -0.45)
const GAUGE := 6  # LED de la jauge, sur la bande orange du flanc tourné vers le joueur
const TIP := Vector3(0, 0, -0.33)  # bout du pavillon, dans le repère de la buse
const POPS := 11  # sons d'expulsion (sounds/vacuum_pop)
const LOOP_FROM := 3.0  # vacuum_on.wav : démarrage du moteur, puis boucle jusqu'au bout (s)

var p: Player
var tank: Array[MeshInstance3D] = []
var gauge: Array[MeshInstance3D] = []
var nozzle := Node3D.new()
var lamp := StandardMaterial3D.new()
var _sucking := 0.0  # aspiration récente (vibration, voyant)
var _motor: AudioStreamPlayer3D  # démarrage puis boucle (créés par _sounds : pas pour le modèle seul)
var _motor_off: AudioStreamPlayer3D  # extinction
var _humming := false
var _zapped := false  # « sac plein » déjà signalé pendant cet appui
var _pops: Array[AudioStream] = []
var _pop := 0  # dernier pop joué
var _popper: AudioStreamPlayer3D  # polyphonique : les pops se chevauchent à pleine cadence
var _mute := DisplayServer.get_name() == "headless"  # voir Sfx


func build(player: Player) -> void:
	p = player
	shape(p.world)
	_sounds()
	GameState.items_changed.connect(_fill_tank)
	GameState.money_changed.connect(_fill_tank)  # un achat peut agrandir l'inventaire
	_fill_tank()


## L'aspirateur seul, sans joueur, sons ni réserve (vue d'un autre joueur : SpectateHand, qui fige _process).
func shape(w: MineFloor, skin := "") -> void:
	position = REST
	var slate := w.material(Color(0.2, 0.23, 0.26))
	var brass := w.material(Color(0.8, 0.62, 0.3))
	var metal := w.material(Color(0.68, 0.7, 0.73))
	_box(Vector3(0.13, 0.12, 0.26), Vector3(0, 0, 0.02), slate)
	var band := w.material(Color(0.95, 0.55, 0.12))
	var grip := w.material(Color(0.12, 0.13, 0.15))
	_box(Vector3(0.136, 0.03, 0.2), Vector3(0, 0.03, 0.02), band)
	_box(Vector3(0.05, 0.13, 0.06), Vector3(0, -0.09, 0.09), grip)  # poignée
	# Réservoir vitré sur le dos, fermé par deux bagues de laiton.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.9, 1.0, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	_tube(0.045, 0.045, 0.17, Vector3(0, 0.1, 0.02), glass, self)
	for z in [-0.065, 0.105]:
		_tube(0.05, 0.05, 0.02, Vector3(0, 0.1, z), brass, self)
	for i in SLOTS:
		var nug := MeshInstance3D.new()
		nug.mesh = w.cube(0.028)
		nug.position = Vector3(randf_range(-0.018, 0.018), 0.085 + randf_range(-0.008, 0.012), -0.05 + i * 0.015)
		nug.rotation = Vector3(randf(), randf(), randf()) * TAU
		nug.visible = false
		add_child(nug)
		tank.append(nug)
	# Buse : tube, bagues, pavillon évasé vers l'avant.
	nozzle.position.z = -0.11
	add_child(nozzle)
	_tube(0.028, 0.028, 0.24, Vector3(0, 0, -0.12), metal, nozzle)
	for z in [-0.05, -0.18]:
		_tube(0.035, 0.035, 0.016, Vector3(0, 0, z), brass, nozzle)
	_tube(0.03, 0.062, 0.07, Vector3(0, 0, -0.27), metal, nozzle)
	lamp.albedo_color = Color(0.2, 0.9, 0.4)
	lamp.emission_enabled = true
	lamp.emission = Color(0.2, 1.0, 0.45)
	var led := MeshInstance3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.011
	dot.height = 0.022
	led.mesh = dot
	led.material_override = lamp
	led.position = Vector3(0.066, 0.0, -0.06)
	add_child(led)
	for i in GAUGE:  # de l'arrière vers la buse
		var g := MeshInstance3D.new()
		g.mesh = Shapes.rounded_box(Vector3(0.006, 0.014, 0.022))
		g.position = Vector3(-0.069, 0.03, 0.1 - i * 0.032)  # bande orange : y 0,015 à 0,045, z −0,08 à 0,12
		add_child(g)
		gauge.append(g)
	SkinPalettes.tag(w, self, "vacuum", {slate: "slate", brass: "brass", metal: "metal", band: "band", grip: "grip"}, skin)


func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rounded_box(size)
	mi.position = pos
	mi.material_override = mat
	add_child(mi)


## Cylindre couché le long de z ; back : rayon côté joueur, front : côté buse.
func _tube(back: float, front: float, length: float, pos: Vector3, mat: Material, parent: Node3D) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = back
	cm.bottom_radius = front
	cm.height = length
	cm.radial_segments = 16
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.rotation.x = PI / 2  # haut du cylindre vers +z (le joueur), bas vers la buse
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


## Action secondaire maintenue : attire les pépites du cône, les range dans le sac à bout de buse. Seules les plus
## proches, autant qu'il reste de place, viennent : plein, il ne soulève plus toute la salle.
func suck() -> void:
	_sucking = 0.12
	var fwd := -p.cam.global_basis.z
	var tip := p.cam.global_position + fwd * 0.5
	var reach := GameState.value("range")
	var pull := GameState.value("suction")
	var room := GameState.bag_capacity() - GameState.bag_count()
	var cone := []  # [distance, pépite]
	var lift := p.world.elevator
	var shut := lift.glass_shut()  # rien n'est aspiré au travers de la porte vitrée fermée
	var inside := lift.in_cabin(p.cam.global_position)
	for f in p.world.pool:
		if not f.active or f in p.held:
			continue
		if shut and lift.in_cabin(f.global_position) != inside:
			if Engine.get_physics_frames() - f.claimed < 3:  # lancée juste avant la fermeture : elle ne passe pas
				f.linear_velocity = Vector3.ZERO
			continue
		var to := tip - f.global_position
		var d := to.length()
		if d < 0.5 or (d < reach and fwd.dot(-to / d) > CONE):
			cone.append([d, f])
	if cone.size() > room:
		cone.sort_custom(func(a, b): return a[0] < b[0])
	for k in cone.size():
		var f: Fragment = cone[k][1]
		if k >= room:
			_jiggle(f)
		elif cone[k][0] < 0.5:
			if GameState.store(f.mat, f.value):
				p.world.sfx.at("pick", f.global_position, -10.0, 0.15)
				f.deactivate()
		else:
			f.linear_velocity = (tip - f.global_position).normalized() * pull
			f.claimed = Engine.get_physics_frames()  # le collecteur la laisse à l'aspirateur


## Pépite sans place dans le sac : un frémissement de temps en temps, sans venir.
static func _jiggle(f: Fragment) -> void:
	if randf() < 0.06 and f.linear_velocity.length_squared() < 0.05:
		f.linear_velocity += Vector3(randf_range(-0.3, 0.3), randf_range(0.4, 0.8), randf_range(-0.3, 0.3))


## Clic droit : expulse une pépite tirée au hasard dans le sac.
func expel() -> void:
	var m := Stash.pick(GameState.inventory)
	if m.is_empty():
		return
	# Elle sort de la buse, à droite, et file vers ce que vise le réticule (tout droit si c'est trop près).
	var cam := p.cam
	var fwd := -cam.global_basis.z
	var muzzle := nozzle.to_global(TIP)
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + fwd * 40.0, 1)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	var aim: Vector3 = hit.position if hit and cam.global_position.distance_to(hit.position) > 1.2 else cam.global_position + fwd * 40.0
	var dir := (aim - muzzle).normalized()
	var f := p.world.spawn_fragment(m, GameState.take(m), muzzle, dir * Player.THROW + p.velocity * 0.5)
	if f:
		expelled.emit(f)
	# Portée d'envoi : distance parcourue avant d'être tombée d'un mètre ; la gravité s'y plie le temps de la couvrir.
	var reach := GameState.value("throw_range")
	var g := 2.0 * Player.THROW * Player.THROW / (float(ProjectSettings.get_setting("physics/3d/default_gravity")) * reach * reach)
	if f and g < 1.0:
		f.glide(g, reach / Player.THROW)
	_pop = _pop % POPS + 1
	if not _mute:
		(_popper.get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(_pops[_pop - 1], 0.0, -4.0)
	position = REST + Vector3(0, 0.01, 0.035)
	create_tween().tween_property(self, "position", REST, 0.12)


func _process(delta: float) -> void:
	if p == null:  # modèle seul (SpectateHand) : elle l'anime elle-même
		return
	_sucking -= delta
	var on := _sucking > 0.0
	nozzle.position.x = randf_range(-0.003, 0.003) if on else 0.0
	lamp.emission_energy_multiplier = 3.0 if on else 0.4
	var full := GameState.bag_count() >= GameState.bag_capacity()
	if on and full and not _zapped:  # plein en aspirant, ou aspiration lancée sac plein : un petit « zap »
		p.world.sfx.at("full", global_position, -6.0)
		GameState.journal.record("full")
	_zapped = on and full
	var hum := on and not full
	if hum != _humming and not _mute:
		_humming = hum
		if hum:
			_motor_off.stop()
			_motor.play()
		else:
			_motor.stop()
			_motor_off.play()


func _sounds() -> void:
	_motor = AudioStreamPlayer3D.new()
	_motor_off = AudioStreamPlayer3D.new()
	_popper = AudioStreamPlayer3D.new()
	var on: AudioStreamWAV = load("res://sounds/vacuum_on.wav")
	on.loop_mode = AudioStreamWAV.LOOP_FORWARD
	on.loop_begin = int(LOOP_FROM * on.mix_rate)
	on.loop_end = int(on.get_length() * on.mix_rate) - 1
	_motor.stream = on
	_motor_off.stream = load("res://sounds/vacuum_off.wav")
	for k in POPS:
		_pops.append(load("res://sounds/vacuum_pop/pop_%d.wav" % (k + 1)))
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = 8
	_popper.stream = poly
	for a in [_motor, _motor_off, _popper]:
		a.unit_size = 1.5
		a.volume_db = -8.0 if a != _popper else 0.0
		add_child(a)
	if not _mute:
		_popper.play()


## Réservoir : autant de pépites que de dixièmes de l'inventaire remplis, dans les couleurs de son contenu.
func _fill_tank() -> void:
	var colors: Array[Color] = []
	for m in Stash.order(GameState.inventory):
		for k in GameState.count(m):
			colors.append(Economy.color(m))
	show_tank(colors, float(colors.size()) / maxi(GameState.bag_capacity(), 1), p.world)


## Réservoir et jauge : colors, le contenu dans l'ordre ; fill, la part remplie (0 à 1).
func show_tank(colors: Array[Color], fill: float, w: MineFloor) -> void:
	var shown := mini(SLOTS, ceili(SLOTS * fill)) if not colors.is_empty() else 0
	light(gauge, fill, w)
	for i in SLOTS:
		tank[i].visible = i < shown
		if i < shown:
			tank[i].material_override = w.material(colors[floori(float(i) / shown * colors.size())])


## Jauge de LED (aspirateur, seau) : une allumée dès la première pépite, vertes, orange, la dernière rouge ; plein :
## toutes rouges.
static func light(leds: Array[MeshInstance3D], fill: float, w: MineFloor) -> void:
	var n := leds.size()
	var lit := ceili(fill * n)
	for i in n:
		var c := Color(0.3, 1.0, 0.4) if i < floori(n * 0.5) else Color(1.0, 0.7, 0.15) if i < n - 1 else Color(1.0, 0.15, 0.1)
		if fill >= 1.0:
			c = Color(1.0, 0.15, 0.1)
		leds[i].material_override = w.material(c, true) if i < lit else w.material(Color(0.07, 0.08, 0.09))
