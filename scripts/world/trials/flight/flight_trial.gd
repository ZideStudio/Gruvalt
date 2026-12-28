class_name FlightTrial
extends RoomTrial
## « Le Roombot volant » : un Roombot à hélices (FlyingBot) descend de l'extracteur et se glisse sous le joueur, qui
## vole avec lui (Player.drive) : avancer suit le regard, en hauteur aussi (regarder en l'air fait monter) ; sauter
## fait monter, s'accroupir descendre ; un peu d'inertie, et l'on glisse le long des murs, des meubles et du bord des
## cerceaux sans dégâts. Les cerceaux (Hoops) jalonnent un parcours tracé, un seul allumé : le traverser allume le
## suivant. Tous traversés à temps (longueur du parcours / vitesse × slack) :
## gagné. Le robot porte le joueur au-dessus du sol (jamais dans le sol) ; au-dessus du cerceau allumé sans redescendre,
## la carte « s'accroupir » s'affiche. À la fin, le robot le redescend, se pose, puis remonte dans l'extracteur.
## Départ commun, même en solo : dans le noir (TrialRoom.place), le joueur est posé devant la porte palière, face au
## centre ; la route part de là, puis le robot descend le chercher.

enum Step { ARRIVE, FLY, LAND }

const ARRIVE := 1.6  # le robot rejoint le joueur (s)
const ACCEL := 9.0  # inertie du vol (m/s²)
const LIFT := 0.65  # montée et descente, en part de la vitesse
const HEADROOM := 0.6  # la tête reste sous le plafond (m)
const CENTER := 0.9  # centre du joueur, au-dessus de ses pieds (passage des cerceaux)
const REACTION := 2.0  # temps offert en plus du parcours (s)
const DESCENT := 2.6  # vitesse de la redescente finale (m/s)
const LIFT_UP := 2.5  # le joueur monte sur le robot (m/s)
const STUCK := 1.0  # au-dessus du cerceau sans descendre, avant l'aide (s)
const START := 3.0  # départ : à cette distance du mur de la gaine (m)

var bot: FlyingBot
var hoops: Hoops
var step := Step.ARRIVE
var left := 0.0
var passed := 0
var count := 5
var _t := 0.0
var _prev := Vector3.ZERO
var _mouth := Vector3.ZERO
var _inside := Vector3.ZERO  # dans le caisson de l'extracteur, où le robot disparaît
var _above := 0.0  # temps passé au-dessus du cerceau allumé sans descendre (s)
var _help: CrouchHelp
var _flown := 0.0  # temps de vol (classement)


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "flight"
	dim = 0.2


func begin() -> void:
	var half := MineFloor.ROOM_HALF
	count = int(value("count"))
	var from := Vector3(0.0, 0.0, -half + START)  # le départ, le même pour tous
	hoops = Hoops.new()
	add_child(hoops)
	hoops.ahead = int(value("ahead"))
	hoops.build(w, half, count, value("radius"), value("moving"), from, share.rng)
	count = hoops.order.size()
	left = hoops.path(from) / value("speed") * value("slack") + REACTION
	venue.place(from, _call)


## Joueur au départ, lumière revenue : le robot descend de l'extracteur le chercher.
func _call() -> void:
	var at := w.level.to_local(w.extractor.global_position)
	_mouth = w.level.to_global(Vector3(at.x, Extractor.MOUTH_Y, at.z))
	_inside = w.level.to_global(Vector3(at.x, MineFloor.HEIGHT - 0.4, at.z))
	_help = CrouchHelp.new(w)
	bot = FlyingBot.new()
	add_child(bot)
	bot.build(w)
	bot.global_position = _mouth
	w.extractor.spit()


func play(delta: float) -> void:
	if bot == null:  # encore dans le noir du départ
		return
	_t += delta
	var p := w.player
	match step:
		Step.ARRIVE:
			bot.global_position = _mouth.lerp(p.global_position, smoothstep(0.0, 1.0, _t / ARRIVE))
			if _t >= ARRIVE:
				if count == 0:  # aucun cerceau n'a trouvé de place : rien à traverser
					end(true)
					return
				step = Step.FLY
				p.drive = _drive
				_prev = w.level.to_local(p.global_position) + Vector3.UP * CENTER
				hoops.light(hoops.order[0])
		Step.FLY:
			left -= delta
			_flown += delta
			var now := w.level.to_local(p.global_position) + Vector3.UP * CENTER
			if hoops.crossed(hoops.order[passed], _prev, now):
				passed += 1
				w.sfx.at("synth_hoop", p.global_position + Vector3.UP, -3.0)
				if passed >= count:
					hoops.light(-1)
					end(true)
					return
				hoops.light(hoops.order[passed])
			_prev = now
			_stuck(delta, now)
			if left <= 0.0:
				end(false)
				return
	var sub := tr("TRIAL_FLIGHT_HOOPS") % [passed, count] + "  ·  " + clock(left)
	screen(tr("TRIAL_FLIGHT_GO") if step == Step.FLY else tr("TRIAL_FLIGHT_BOARD"), SCREEN_BLUE, WHITE, false, sub)


## Classement (TrialScore) : réussie, le temps de vol ; ratée, les cerceaux traversés.
func result() -> Vector2:
	return Vector2(_flown, 0.0) if won else Vector2(passed, 0.0)


## Le robot porte le joueur (poses : Pose.riding, l'hologramme vole avec lui).
func carries() -> bool:
	return step != Step.ARRIVE and is_instance_valid(bot) and w.player.drive == _drive


## Au-dessus du cerceau allumé (à portée, plus haut que lui) sans redescendre depuis STUCK s : la carte « s'accroupir ».
func _stuck(delta: float, now: Vector3) -> void:
	var c := hoops.center(hoops.order[passed])
	var over := now.y > c.y + 1.0 and Vector2(now.x - c.x, now.z - c.z).length() < hoops.radius + 1.5
	_above = _above + delta if over and w.player.velocity.y > -0.5 else 0.0
	if _above > STUCK:
		_help.show()


## Vitesse du vol : direction voulue (à plat), montée (saut +1, accroupi -1) ; redescente seule à la fin. Les pieds du
## joueur restent à la hauteur du dessus du robot : le robot ne s'enfonce jamais dans le sol.
func _drive(dir: Vector3, lift: float, delta: float) -> Vector3:
	var speed := value("speed")
	var ahead := -w.player.global_basis.z  # avancer suit le regard, sa pente comprise
	var f := dir.dot(ahead)
	dir += (-w.player.cam.global_basis.z - ahead) * f
	var want := Vector3.DOWN * DESCENT if step == Step.LAND else dir * speed + Vector3.UP * lift * speed * LIFT
	var v := w.player.velocity.move_toward(want, ACCEL * delta)
	var feet := w.level.to_local(w.player.global_position).y
	if feet < FlyingBot.TOP:
		v.y = maxf(v.y, LIFT_UP if step != Step.LAND else 0.0)
	var head := feet + w.player.motion.cap.height
	if head > MineFloor.HEIGHT - HEADROOM and v.y > 0.0:
		v.y = 0.0
	return v


## Le robot reste sous les pieds du joueur, en toute phase (la redescente finale se joue pendant l'écran de résultat).
func _physics_process(_delta: float) -> void:
	if step == Step.ARRIVE or not is_instance_valid(bot):
		return
	var p := w.player
	bot.global_position = p.global_position - Vector3.UP * FlyingBot.TOP
	bot.rotation.y = p.rotation.y
	var feet := w.level.to_local(p.global_position).y
	if step == Step.LAND and (p.is_on_floor() or feet <= FlyingBot.TOP + 0.05) and p.drive == _drive:
		p.drive = Callable()
		bot.leave(_inside)
		w.extractor.spit(1.6)
		set_physics_process(false)


func stop() -> void:
	if _help:
		_help.clear()
	if hoops:
		hoops.light(-1)
	if step == Step.ARRIVE and bot and not exiting:
		bot.leave(_inside)
		set_physics_process(false)
	step = Step.LAND


func _exit_tree() -> void:
	if w.player.drive == _drive:
		w.player.drive = Callable()
	super()
