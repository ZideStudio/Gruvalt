class_name DinoTrial
extends RoomTrial
## « Le jeu du dino » : une course sur tout le grand écran (DinoRun, dessinée en noir et blanc par BoardDino), pilotée
## depuis la salle : sauter fait sauter le dino, s'accroupir le fait se baisser (et retomber vite en l'air). Tenir time
## secondes (trials.dino : plus long et plus rapide aux niveaux élevés). Les lives premiers chocs sont pardonnés : le
## dino court toujours, le bloc ou l'oiseau heurté pâlit ; au suivant, il reste à terre un instant et c'est perdu (en
## groupe, il se relève et court jusqu'au bout). Les touches comptent même en l'air : le joueur n'attend pas d'avoir
## atterri pour faire sauter le dino.

const CRASH := 1.0  # le dino reste à terre avant l'écran d'échec (s)
const LED := Color(0.3, 0.3, 0.3)  # LED de derrière l'écran : du gris, comme l'image

var run: DinoRun
var _down := 0.0  # temps depuis le choc (s)


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "dino"


func begin() -> void:
	var b := w.board
	run = DinoRun.new()
	run.rng = share.rng
	run.width = b.res.x * DinoRun.HEIGHT / b.res.y
	run.length = value("time")
	run.speed = value("speed")
	run.top = value("top")
	run.gap = Vector2(value("gap_min"), value("gap_max"))
	run.birds = value("birds")
	run.lives = int(value("lives"))
	run.start()
	b.show_dino(run)
	b.leds(true, LED)
	_led = LED


func play(delta: float) -> void:
	var p := w.player
	var free := not p.locked and not p.menu_open
	if run.dead:
		run.step(delta, false, false)
		run.time += delta  # en groupe, la course compte encore : fin en même temps que les autres
		_down += delta
		if _down >= CRASH and not fail():
			_down = 0.0
			run.revive()
		return
	if run.step(delta, free and Input.is_action_just_pressed("jump"), free and Input.is_action_pressed("crouch")):
		w.sfx.ui("error", -4.0)
	elif run.time >= run.length:
		end(true)


func stop() -> void:
	w.board.dino = null
