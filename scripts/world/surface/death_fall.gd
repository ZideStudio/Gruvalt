class_name DeathFall
extends Node
## Mort du joueur, dehors au 0, ou dans la cabine qui tombe sans fin s'il est rentré trop tard (OutsideAir) : il
## tombe sur le côté (la vue roule et descend au ras du sol, petit rebond), ne bouge plus, ses yeux se ferment tout à
## fait (Eyelids), « VOUS ÊTES MORT » (DeathScreen), puis il se réveille dans le lit du -1 de sa phase
## (SleepSequence.wake_in) : cabine au -1, fusibles à leur place du moment, tournevis (aspiré au 0, ToolStrip) rendu à
## la caisse, refermée, une mort de plus (GameState.outside_deaths) ; à la deuxième, la carte « Tu as compris »
## (repère sur les portes de la cabine).

const ROLL := 1.4  # la vue roule sur le côté (rad)
const LOW := 0.22  # œil au ras du sol (m au-dessus du point du joueur)
const FALL := 0.5  # chute (s)
const STILL := 1.2  # immobile, les yeux ouverts, avant qu'ils se ferment (s)
const CARD_AFTER := 4.0  # du réveil à la carte de la deuxième mort (s)

var w: MineFloor


static func begin(world: MineFloor) -> void:
	if world.has_node("DeathFall"):
		return
	var d := DeathFall.new()
	d.name = "DeathFall"
	d.w = world
	world.add_child(d)


func _ready() -> void:
	_run()


func _run() -> void:
	var p := w.player
	var lids: Eyelids = w.needs.effects.lids
	if is_instance_valid(p.grabbed):
		p.grabbed.release()
		p.grabbed = null
	p.locked = true
	p.drive = func(_dir, _lift, _delta): return Vector3.ZERO
	p.look = func(_d): pass
	p.velocity = Vector3.ZERO
	p.show_tools(false)
	var stand := p.cam.position.y
	var t := create_tween()
	t.tween_property(p.cam, "rotation:z", ROLL, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(p.cam, "position:y", LOW, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(p.cam, "rotation:x", 0.05, FALL)
	t.tween_callback(func():
		w.sfx.at("land", p.global_position, -4.0, 0.1)
		p.shake(0.25))
	t.tween_property(p.cam, "position:y", LOW + 0.07, 0.1).set_ease(Tween.EASE_OUT)
	t.tween_property(p.cam, "position:y", LOW, 0.14).set_ease(Tween.EASE_IN)
	await t.finished
	await get_tree().create_timer(STILL, false).timeout
	await lids.fall_asleep().finished
	var screen := DeathScreen.new()
	w.add_child(screen)
	await screen.finished
	p.cam.rotation = Vector3.ZERO
	p.cam.position.y = stand
	p.drive = Callable()
	p.look = Callable()
	respawn(w)
	queue_free()


## Réveil au lit du -1, la cabine à son étage, le tableau électrique comme au début : revissé, fusibles à leur place.
static func respawn(w: MineFloor) -> void:
	var e := w.elevator
	GameState.outside_deaths += 1
	Fuses.reset()
	GameState.carry("screwdriver", false)
	if not GameState.toolbox.is_empty():
		GameState.toolbox = "closed"  # le tournevis est retourné dans la caisse
	if w.player.tool == Player.Tool.FUSE:
		w.player.tool = Player.Tool.NONE
	GameState.floor_num = int(Economy.data.last_floor)
	GameState.max_floor = mini(GameState.max_floor, GameState.floor_num)
	GameState.save_game()
	w.needs.effects.override = false
	for c in e.get_children():
		if c is ElevatorCrash:  # chute perdue (sorti, puis portes refermées) : elle s'arrête là
			c.queue_free()
	e.set_powered(true, false)
	e.riding = false
	e.warn(0.0)
	e.alarm(0.0)
	e._message_time = 0.0
	w.build_level(GameState.floor_num)
	e.fuses.rebuild()
	SleepSequence.wake_in(w)
	if GameState.outside_deaths == 2:
		w.get_tree().create_timer(CARD_AFTER, false).timeout.connect(func():
			if is_instance_valid(w):
				InfoTips.story(w, "understood"))
