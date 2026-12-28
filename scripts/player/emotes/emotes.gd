class_name Emotes
extends Node
## Emotes du joueur, choisies à la roue (EmoteWheel, touche « emote », G par défaut) : un signe de la main ; la pioche
## levée (sortie pour de vrai) ; le seau sur la tête (sorti pour de vrai, la vue dedans, tant qu'on ne fait rien
## d'autre que bouger) ; l'étoile au sol (outil rangé, couché bras et jambes écartés, regard au plafond ; on se relève
## au premier geste : bouger, sauter, cliquer, prendre un outil). Un geste (STOPS : avalé) ou un outil pris y met fin.
## Montrées aux autres par la pose (Pose.emote : current, jusqu'au début de leur fin) : hologrammes (HologramEmote),
## vue regardée (SpectateHand). La main de la vue (ToolDeploy) les joue par hand().

enum { NONE, WAVE, PICK, BUCKET, STAR }
const ORDER := [WAVE, PICK, BUCKET, STAR]  ## places de la roue : haut, droite, bas, gauche
const NAMES := {WAVE: "EMOTE_WAVE", PICK: "EMOTE_PICK", BUCKET: "EMOTE_BUCKET", STAR: "EMOTE_STAR"}
const ICONS := {WAVE: "wave", PICK: "pickaxe", BUCKET: "bucket", STAR: "starfish"}
const TIMED := {WAVE: 2.4, PICK: 2.6}  ## s : elles finissent d'elles-mêmes ; les autres attendent un geste
const IN := {WAVE: 0.3, PICK: 0.45, BUCKET: 0.55, STAR: 0.9}  ## s pour s'y mettre
const OUT := {WAVE: 0.3, PICK: 0.4, BUCKET: 0.5, STAR: 0.8}  ## s pour en sortir
const RAISE := Vector3(-0.05, 0.32, 0.05)  ## main de la vue levée (pioche), dans le repère de la caméra
const HELMET := Vector3(0.0, 0.13, 0.0)  ## fond du seau au-dessus de l'œil : son bord passe sous les yeux
const LOW := 0.28  ## m : œil couché
const LIE := 1.72  ## m, des pieds au haut de la tête : couché en étoile, la tête reste sous l'œil
const SKY := 1.25  ## rad : regard vers le plafond, couché
const STOPS := ["hit", "alt", "grab", "throw", "inspect"]  ## gestes qui y mettent fin, avalés

var current := NONE  ## celle qu'on montre aux autres (Pose.emote) ; NONE dès qu'elle finit
var playing := NONE  ## celle que joue notre vue, jusqu'au bout de sa sortie
var k := 0.0  ## 0 à 1 : entrée, tenue, sortie
var _p: Player
var _t := 0.0
var _next := NONE
var _pitch := 0.0  ## tangage au début de la descente ou de la remontée (étoile)


func setup(player: Player) -> void:
	_p = player


## On peut en lancer une : rien d'autre ne tient le joueur (écran, menu, vol, cinéma, besoin).
func can() -> bool:
	return not _p.locked and not _p.menu_open and not _p.drive.is_valid() and not _p.cine.on \
		and _p.world.needs.posture() == Pose.STAND


## Celle-ci est possible : la pioche ou le seau sur soi.
func usable(e: int) -> bool:
	match e:
		PICK:
			return Player.Tool.PICKAXE in _p.unlocked_tools()
		BUCKET:
			return Player.Tool.BUCKET in _p.unlocked_tools()
	return true


## Lance e ; celle en cours finit d'abord.
func play(e: int) -> void:
	if not can() or not usable(e):
		return
	if playing != NONE:
		_next = e
		stop()
		return
	playing = e
	current = e
	if Net.social():
		GameState.journal.group.add("emotes")  # statistiques du groupe
	k = 0.0
	_t = 0.0
	_pitch = _p.cam.rotation.x
	var t: Player.Tool = {PICK: Player.Tool.PICKAXE, BUCKET: Player.Tool.BUCKET}.get(e, Player.Tool.NONE)
	if e != WAVE and _p.tool != t:  # l'étoile range l'outil en main
		_p.tool = t
		_p.show_tools(true)


func stop() -> void:
	if current != NONE:
		current = NONE
		_pitch = _p.cam.rotation.x


## Couché ou en train de s'y mettre ou de se relever : il ne marche pas.
func pinned() -> bool:
	return playing == STAR


## Pose de la main de la vue (ToolDeploy) pendant une emote, de base (sa pose) à celle de l'emote selon k : pioche
## levée qui oscille, seau retourné sur la tête (l'œil dedans).
static func hand(e: int, k_in: float, base: Transform3D, tool: Node3D) -> Transform3D:
	if k_in <= 0.0 or tool == null:
		return base
	var s := smoothstep(0.0, 1.0, k_in)
	if e == PICK:
		var wob := sin(Time.get_ticks_msec() / 1000.0 * 6.0) * 0.06
		return base.interpolate_with(Transform3D(Basis(Vector3.BACK, -0.2 + wob) * Basis(Vector3.RIGHT, 0.5), RAISE) * base, s)
	if e == BUCKET:
		var helmet := Transform3D(Basis(Vector3.RIGHT, PI) * Basis.from_scale(tool.scale), HELMET)
		return base.interpolate_with(helmet * tool.transform.affine_inverse(), s)
	return base


## Repère du corps d'un autre joueur en étoile (origine aux pieds), debout à origin et yaw, couché à w : il bascule en
## arrière, ses pieds glissent devant, la tête descend tout droit ; back : le dos posé (épaisseur du corps).
static func starfish(origin: Vector3, yaw: float, w: float, back: float) -> Transform3D:
	var a := w * PI / 2.0
	var ahead := Basis(Vector3.UP, yaw) * Vector3.FORWARD * LIE * sin(a)
	return Transform3D(Basis.from_euler(Vector3(a, yaw, 0.0)), origin + ahead + Vector3.UP * back * sin(a))


## Suit l'emote want d'un autre joueur (sa pose) : s = [emote jouée, avancée] ; elle entre et sort à ses durées, une
## nouvelle attend la fin de la précédente.
static func follow(s: Array, want: int, delta: float) -> void:
	if s[0] == NONE:
		s[0] = want
	if s[0] == NONE:
		return
	var on: bool = want == s[0]
	s[1] = move_toward(s[1], 1.0 if on else 0.0, delta / float((IN if on else OUT)[s[0]]))
	if s[1] <= 0.0 and not on:
		s[0] = want


func _unhandled_input(e: InputEvent) -> void:
	if current == NONE or e.is_echo():
		return
	for a: String in STOPS:
		if e.is_action_pressed(a):
			stop()
			get_viewport().set_input_as_handled()
			return
	for i in Player.SLOTS:
		if e.is_action_pressed("tool_%d" % (i + 1)):
			stop()  # l'outil sort pendant ce temps


func _physics_process(delta: float) -> void:
	if playing == NONE:
		return
	_t += delta
	var t: Player.Tool = {PICK: Player.Tool.PICKAXE, BUCKET: Player.Tool.BUCKET}.get(playing, Player.Tool.NONE)
	if current != NONE:
		if t == Player.Tool.NONE or (_p.deploy.shown == t and _p.deploy.k >= 1.0):  # l'outil d'abord sorti
			k = move_toward(k, 1.0, delta / float(IN[playing]))
		if _t > float(TIMED.get(playing, INF)) or not can() or (playing != WAVE and _p.tool != t) or (playing == STAR and _moving()):
			stop()
	else:
		k = move_toward(k, 0.0, delta / float(OUT[playing]))
	var shown := playing in [PICK, BUCKET]
	_p.deploy.emote = playing if shown else NONE
	_p.deploy.emote_k = k if shown else 0.0
	if playing == STAR:
		_lie()
	if k <= 0.0 and current == NONE:
		playing = NONE
		if _next != NONE:
			var n := _next
			_next = NONE
			play(n)


## Étoile : l'œil descend au sol et se tourne vers le plafond, puis remonte et revient droit ; couché, le regard est
## libre.
func _lie() -> void:
	var s := smoothstep(0.0, 1.0, k)
	_p.cam.position.y = lerpf(_p.cam.position.y, LOW, s)
	if current != NONE and k < 1.0:
		_p.cam.rotation.x = lerpf(_pitch, SKY, s)
	elif current == NONE:
		_p.cam.rotation.x = lerpf(0.0, _pitch, s)


func _moving() -> bool:
	return not _p.menu_open and (Input.get_vector("left", "right", "forward", "back") != Vector2.ZERO
		or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("crouch"))
