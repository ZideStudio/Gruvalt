class_name VacuumGun
extends Node3D
## Aspirateur en main (l'« aspistolet » à l'écran ; maillages : VacuumModel) : réservoir vitré où l'on voit
## l'inventaire se remplir (une pépite pour chaque dixième de la capacité, à ses couleurs), jauge de LED sur la bande
## du flanc (remplissage de l'aspirateur et du sac à dos), voyant vert qui s'allume en aspirant, gâchette tirée en
## aspirant et à chaque tir. Action secondaire maintenue : aspire les pépites du cône, autant qu'il reste de place (les plus proches ;
## les autres frémissent à peine) ; action principale : en expulse une tirée au hasard, de la buse vers le réticule,
## avec un petit recul, d'autant moins tombante que la portée d'envoi est grande. Seul moyen de le vider. Sons : moteur qui démarre, tourne en boucle, puis s'éteint (au
## relâchement ou sac plein) ; un « pop » par pépite expulsée, dans l'ordre (1 à POPS, puis de nouveau 1).

signal expelled(f: Fragment)  ## pépite qui sort de la buse (TargetsTrial la suit jusqu'aux cibles)

const CONE := 0.8  # cosinus du demi-angle d'aspiration (~37°)
const SLOTS := 10  # pépites visibles dans le réservoir, sac plein
const REST := Vector3(0.3, -0.3, -0.45)
const GAUGE := 6  # LED de la jauge, sur la bande du flanc tourné vers le joueur
const TIP := Vector3(0, 0, -0.33)  # bout du pavillon, dans le repère de la buse
const POPS := 11  # sons d'expulsion (sounds/vacuum_pop)
const LOOP_FROM := 3.0  # vacuum_on.wav : démarrage du moteur, puis boucle jusqu'au bout (s)
const TANK_SAMPLES := 100  # couleurs du contenu échantillonnées pour le réservoir
const PULL_SPEED := 10.0  # gâchette : course complète en 1/PULL_SPEED s

var p: Player
var tank: Array[MeshInstance3D] = []
var gauge: Array[MeshInstance3D] = []
var nozzle := Node3D.new()
var trigger: Node3D  # pivot de la gâchette (VacuumModel.pull)
var lamp := StandardMaterial3D.new()
var _sucking := 0.0  # aspiration récente (vibration, voyant)
var _pull := 0.0  # gâchette, 0 à 1
var _motor: AudioStreamPlayer3D  # démarrage puis boucle (créés par _sounds : pas pour le modèle seul)
var _motor_off: AudioStreamPlayer3D  # extinction
var _humming := false
var _zapped := false  # « sac plein » déjà signalé pendant cet appui
var _pops: Array[AudioStream] = []
var _pop := 0  # dernier pop joué
var _popper: AudioStreamPlayer3D  # polyphonique : les pops se chevauchent à pleine cadence
var _mute := DisplayServer.get_name() == "headless"  # voir Sfx
var stream := VacuumStream.new(self)  # pépites tirées vers la buse


func build(player: Player) -> void:
	p = player
	shape(p.world)
	_sounds()
	GameState.items_changed.connect(_fill_tank)
	GameState.money_changed.connect(_fill_tank)  # un achat peut agrandir l'inventaire
	_fill_tank()


## L'aspirateur seul, sans joueur, sons ni réserve (vue d'un autre joueur : SpectateHand, qui fige _process).
func shape(w: MineFloor, skin := "") -> void:
	VacuumModel.build(self, w, skin)


## Action secondaire maintenue : attire les pépites du cône, les range dans le sac à bout de buse. Seules les plus
## proches, autant qu'il reste de place, viennent : plein, il ne soulève plus toute la salle (VacuumStream).
func suck() -> void:
	_sucking = 0.12
	stream.tick()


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
	var n := mini(GameState.fuse(), GameState.count(m))  # fusion : jusqu'à k pépites du minerai en une
	var v := 0.0
	for k in n:
		v += GameState.take(m)
	var f := p.world.spawn_fragment(m, v, muzzle, dir * Player.THROW + p.velocity * 0.5, n)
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
	_pull = 1.0  # relâchée ensuite par _process, à chaque tir
	position = REST + Vector3(0, 0.01, 0.035)
	create_tween().tween_property(self, "position", REST, 0.12)


func _process(delta: float) -> void:
	if p == null:  # modèle seul (SpectateHand) : elle l'anime elle-même
		return
	_sucking -= delta
	var on := _sucking > 0.0
	if not on and not stream.towed.is_empty():  # aspiration lâchée : le flot retombe
		stream.release()
	nozzle.position.x = randf_range(-0.003, 0.003) if on else 0.0
	_pull = move_toward(_pull, 1.0 if on else 0.0, delta * PULL_SPEED)
	VacuumModel.pull(trigger, _pull)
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
		a.bus = AudioBuses.WORLD
		add_child(a)
	if not _mute:
		_popper.play()


## Réservoir : autant de pépites que de dixièmes de l'inventaire remplis, dans les couleurs de son contenu.
func _fill_tank() -> void:
	var order := Stash.order(GameState.inventory)
	var total := 0
	for m in order:
		total += GameState.count(m)
	var colors: Array[Color] = []  # chaque minerai à sa part, sur au plus TANK_SAMPLES (des milliers avec la fusion)
	for m in order:
		for k in ceili(float(GameState.count(m)) * TANK_SAMPLES / maxi(total, TANK_SAMPLES)):
			colors.append(Economy.color(m))
	show_tank(colors, float(GameState.bag_count()) / maxi(GameState.bag_capacity(), 1), p.world)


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
