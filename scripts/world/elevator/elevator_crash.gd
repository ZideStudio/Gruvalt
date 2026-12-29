class_name ElevatorCrash
extends Node
## Chute de la cabine au bout d'une phase (Surface) : la phase suivante commence (GameState.start_phase ; après la
## dernière, elle recommence avec un prestige de plus, « Bravo… » sur l'écran du prix : CabinPower.bravo), la gaine
## change de hauteur, et la cabine tombe du 0 jusqu'au fond de la nouvelle mine, de plus en plus vite, cabine
## éteinte (CabinPower.blackout) jusqu'au choc.
## Le joueur perd pied et s'envole presque jusqu'au plafond (jamais au travers), la vue tremble et se brouille un
## peu, de plus en plus ; au choc, il est plaqué au sol, tout
## tremble, et il reste sonné un moment (flou, vision double, roulis) ; la porte s'ouvre à coup sûr. Par la vitre
## défilent les étages traversés (CrashShaft). Enfant de l'ascenseur, le temps de la chute ; elle bouge
## la cabine après le joueur, qui se déplace donc contre la cabine telle que la physique la connaît.
## Douce (soft : portes refermées à la main au 0, DoorPull) : plus longue, il ne décolle qu'à peine, secousses, choc
## et étourdissement atténués. Perdue (doomed : sorti au 0 avant de les refermer) : rien ne change de phase, la cabine
## descend la gaine telle qu'elle est, ralentit et reste suspendue (HANG) ; il y meurt (OutsideAir, DeathFall).

const TIME := 6.5  # durée de la chute (s)
const BOUNCE := 0.9
const BUMP := 0.3  # amplitude du rebond (m)
const FLOAT := Vector2(0.12, 0.5)  # part de la chute où le joueur décolle, puis où il touche presque le plafond
const HEADROOM := 0.06  # entre sa tête et le plafond, au plus haut (m)
const SLAM := 0.12  # au choc, il est plaqué au sol en ce temps (s)
const AFTERSHOCK := 3.2  # tremblement qui s'éteint après le choc (s)
const DAZE := 5.0  # sonné : flou et vision double qui s'estompent (s)
const WOBBLE := 0.16  # secousse de la caméra en plus de Player.shake, au choc (m)
const SWAY := 0.06  # roulis de la caméra, sonné (rad)
const FALL_BLUR := 0.3  # flou léger pendant la chute, atteint au choc
const FALL_WOBBLE := 0.035  # secousse légère de la caméra pendant la chute, atteinte au choc (m)
const SOFT := 0.4  # chute douce : part des secousses, du décollage, du flou et de l'étourdissement
const SOFT_TIME := 1.4  # chute douce : durée multipliée
const HANG := 0.8  # chute perdue : part de la gaine descendue avant de rester suspendue

var soft := false
var doomed := false
var _time := TIME
var _g := 1.0  # force des effets (SOFT en chute douce)
var e: Elevator
var _from := 0.0
var _to := 0.0
var _t := 0.0
var _hit := false
var _arrived := false
var _shaft: CrashShaft  # étages traversés, vus par la vitre
var _daze := CanvasLayer.new()
var _blur := ShaderMaterial.new()


func _init() -> void:
	process_physics_priority = 100  # après le joueur
	process_priority = 100  # après sa caméra (secousse, roulis)


## soft : chute douce (portes refermées à la main) ; doomed : chute perdue (sorti avant), elle ne mène nulle part.
static func start(w: MineFloor, soft := false, doomed := false) -> void:
	var c := ElevatorCrash.new()
	c.e = w.elevator
	c.soft = soft
	c.doomed = doomed
	c._time = TIME * (SOFT_TIME if soft else 1.0)
	c._g = SOFT if soft else 1.0
	w.elevator.add_child(c)
	c._begin()


## Nouvelle phase : la gaine et le 0 changent de hauteur, cabine, joueur et surface y sont reportés tels quels ;
## l'étage du fond est construit sous la cabine.
func _begin() -> void:
	var w := e.world
	CabinPower.blackout(e, true)
	if doomed:  # ni phase ni étage : la gaine telle qu'elle est, jusqu'à sa mort
		_from = e.cabin.position.y
		_to = Shaft.floor_y(int(Economy.data.floor_min) + 1)
		_shaft = CrashShaft.make(w)
		add_child(_shaft)
		e.sound.cut()
		e._say(tr("GOING_DOWN"), 999.0)
		_add_daze()
		return
	var before := e.cabin.position.y
	var last := not Economy.has_phase(GameState.phase + 1)
	if last:
		GameState.climb_prestige()
	GameState.start_phase(GameState.phase if last else GameState.phase + 1)
	NetClimb.announce(WireClimb.Step.FALL, GameState.floor_num)
	e.build_shaft()
	var dy := Shaft.floor_y(int(Economy.data.last_floor) + 1) - before
	w.level.position.y += dy
	e.cabin.position.y += dy
	w.player.global_position.y += dy
	w.prepare_floor(GameState.floor_num)
	_from = e.cabin.position.y
	_to = w.level.position.y
	_shaft = CrashShaft.make(w)
	add_child(_shaft)
	e.sound.cut()
	e._say(tr("GOING_DOWN"), 999.0)
	CabinPower.bravo(e, last)
	_add_daze()


func _physics_process(delta: float) -> void:
	_t += delta
	var w := e.world
	if doomed:  # ralentit, puis suspendue : il n'arrive jamais
		var hang := lerpf(_from, _to, HANG * smoothstep(0.0, 1.0, minf(_t / _time, 1.0)))
		w.player.shake(0.4 * _g)
		var step := hang - e.cabin.position.y
		e.cabin.position.y = hang
		if e._player_inside():
			_carry(step)
		return
	if _arrived:  # arrivé : la salle tremble encore, de moins en moins
		var k := (_t - _time - BOUNCE) / AFTERSHOCK
		w.player.shake(clampf(1.4 * (1.0 - k), 0.0, 1.0) * _g)
		if _t - _time - BOUNCE >= maxf(AFTERSHOCK, DAZE * _g):
			queue_free()
		return
	var y := _to
	if _t < _time:
		var k := _t / _time
		y = lerpf(_from, _to, k * k)  # chute qui accélère, jusqu'au choc
		w.player.shake((0.3 + 0.5 * k) * _g)
	else:
		if not _hit:
			_impact()
		w.player.shake(_g)
		var bt := (_t - _time) / BOUNCE
		y -= BUMP * _g * sin(TAU * bt) * (1.0 - bt)
	var carried := e._player_inside()
	var dy := y - e.cabin.position.y
	e.cabin.position.y = y
	if carried:
		_carry(dy)
	if _t >= _time + BOUNCE:
		_arrived = true
		_shaft.queue_free()
		e._arrive(true)


## Le joueur suit la cabine : il décolle peu à peu jusque sous le plafond, y flotte en se cognant presque, puis le
## choc le plaque au sol ; le reste du temps, il reste entre le plancher et le plafond.
func _carry(dy: float) -> void:
	var p := e.world.player
	var top := Elevator.HALF.y - PlayerMovement.STAND_H - HEADROOM
	var lift := 0.0
	if _t < _time:
		var k := smoothstep(FLOAT.x, FLOAT.y, _t / _time) * _g * _g  # chute douce : il décolle à peine
		lift = top * k - absf(sin(_t * 2.7)) * 0.12 * k
	elif _t - _time < SLAM:
		lift = top * _g * _g * (1.0 - smoothstep(0.0, SLAM, _t - _time))
	if lift > 0.01:
		p.global_position.y = e.cabin.position.y + lift
		p.velocity.y = 0.0
		return
	p.global_position.y += dy
	var rel := p.global_position.y - e.cabin.position.y
	if rel > top:
		p.global_position.y = e.cabin.position.y + top
		p.velocity.y = minf(p.velocity.y, 0.0)
	elif rel < 0.0:
		p.global_position.y = e.cabin.position.y


func _impact() -> void:
	_hit = true
	var w := e.world
	var at := e.cabin.global_position + Vector3.UP
	w.player.shake(_g)
	w.sfx.at("land", at, 10.0 if not soft else 2.0, 0.05)
	w.sfx.at("break", at, 8.0 if not soft else -2.0, 0.05)
	w.sfx.hit(Sfx.HITS, at)
	CabinPower.blackout(e, false)
	e.alarm(1.5)
	e._say(tr("YOU_ARE_ON") % GameState.floor_num, 3.0)


## Flou et vision double (SurfaceShaders.DAZE), dès la chute.
func _add_daze() -> void:
	var sh := Shader.new()
	sh.code = SurfaceShaders.DAZE
	_blur.shader = sh
	var rect := ColorRect.new()
	rect.material = _blur
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_daze.layer = 0  # au-dessus de la 3D et du post-traitement, sous le HUD
	_daze.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_daze)


## Sonné : flou et vision double qui s'estompent, secousse et roulis de la caméra en plus de Player.shake.
func _process(_delta: float) -> void:
	if not _hit:
		_falling()
		return
	var since := _t - _time
	var daze := (1.0 - smoothstep(0.0, DAZE * _g, since)) * _g
	_blur.set_shader_parameter("amount", daze)
	_daze.visible = daze > 0.01
	if not Settings.get_value("shake"):
		return
	var cam := e.world.player.cam
	var s := WOBBLE * _g * pow(clampf(1.0 - since / AFTERSHOCK, 0.0, 1.0), 2.0)
	cam.h_offset += randf_range(-s, s)
	cam.v_offset += randf_range(-s, s)
	cam.rotation.z = sin(since * 2.1) * SWAY * daze


## Pendant la chute : flou et secousse légers, qui montent avec la vitesse.
func _falling() -> void:
	var k := clampf(_t / _time, 0.0, 1.0)
	k *= k * _g
	_blur.set_shader_parameter("amount", FALL_BLUR * k)
	_daze.visible = k > 0.01
	if Settings.get_value("shake"):
		var cam := e.world.player.cam
		var s := FALL_WOBBLE * k
		cam.h_offset += randf_range(-s, s)
		cam.v_offset += randf_range(-s, s)


## « Bravo… » reste affiché jusqu'à la fin de l'étourdissement.
func _exit_tree() -> void:
	if is_instance_valid(e):
		CabinPower.blackout(e, false)
		CabinPower.bravo(e, false)
