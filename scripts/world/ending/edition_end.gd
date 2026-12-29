class_name EditionEnd
extends CanvasLayer
## Fin de la partie en démo et en bêta fermée (Edition) : la sauvegarde est marquée finie, l'écran passe au noir en FADE
## secondes pendant que le joueur peut encore marcher (rien d'autre : ni poste, ni bloc, ni menu, ni départ), puis la
## partie se met en pause, même à plusieurs, et le menu s'ouvre sur l'écran de fin (EndScreen).
## Démo : à la sortie de la cabine, tombée au fond de la phase 2 (watch) ; la partie n'y avance plus, et l'écran revient à
## chaque sortie. Bêta : au 0 de la phase 2, la phrase des vitres finie, portes encore closes (SurfaceArrival) ; rechargée,
## elle reprend au -1. Une sauvegarde venue d'une édition plus longue s'arrête de même.

const FADE := 3.0
const LAYER := 45  # par-dessus le jeu et la console, sous le menu, qui porte l'écran de fin
const LIFT := 0.5  # le noir s'en va, de retour au menu (s)
const POLL := 0.1
const BLOCKED := ["ui_cancel", "inventory", "chat", "emote", "console"]  # touches sans effet pendant le fondu

var w: MineFloor
var _black := ColorRect.new()
var _done := false  # tout noir : le menu a pris le relais


## Étage construit (MineFloor.build_level) : à la sortie de la cabine, la partie s'arrête si l'édition ne va pas plus
## loin ; finie dans une édition plus courte, elle est reprise (GameState.resume).
static func watch(world: MineFloor) -> void:
	if not Edition.over(GameState.phase) and not Edition.past(GameState.finished):
		return
	var f := world.level_floor
	var t := Timer.new()
	t.wait_time = POLL
	t.autostart = true
	t.timeout.connect(func() -> void:
		if not Arrival.player_out(world, f):
			return
		t.stop()
		if Edition.over(GameState.phase):
			begin(world)
		else:
			GameState.resume())
	world.level.add_child(t)


static func begin(world: MineFloor) -> void:
	if world.has_node("EditionEnd"):
		return
	var e := EditionEnd.new()
	e.name = "EditionEnd"
	e.w = world
	world.add_child(e)


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.finish()
	Telemetry.note("end", LogState.take("end"))
	var p := w.player
	w.elevator.locked = true
	p.pointer = func() -> void: pass  # plus rien à utiliser, casser ni ramasser ; il marche encore
	if is_instance_valid(p.grabbed):
		p.grabbed.release()
		p.grabbed = null
	for c in w.get_children():
		if c is ToolInventory:
			c.close()
	_black.color = Color.BLACK
	_black.modulate.a = 0.0
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := create_tween()
	t.tween_property(_black, "modulate:a", 1.0, FADE)
	t.tween_callback(_stop)


## Seuls les appuis : relâcher une touche tenue finit ce qu'elle faisait (roue des emotes).
func _input(e: InputEvent) -> void:
	if _done:
		return
	for a in BLOCKED:
		if e.is_action_pressed(a):
			get_viewport().set_input_as_handled()
			return


## Tout noir : la partie s'arrête derrière l'écran de fin, sans plus rien dessiner de la mine.
func _stop() -> void:
	_done = true
	if is_instance_valid(w.outdoors):
		w.outdoors.leave()  # son ciel gris n'entre pas dans les images de l'écran de fin (EndViews)
	else:
		SaveShot.take(w)
	w.menu.open(true, EndScreen.PAGE)
	get_viewport().disable_3d = true


## Écran de fin quitté (« Menu principal ») : la partie se recharge telle que sauvegardée, derrière le menu.
static func leave(m: PauseMenu) -> void:
	var w := m.world
	w.get_viewport().disable_3d = false
	w.player.pointer = Callable()
	w.restart()
	var e := w.get_node_or_null("EditionEnd") as EditionEnd
	if e:
		e.name = "EditionEndOver"  # la place est libre pour une autre partie
		var t := e.create_tween()
		t.tween_property(e._black, "modulate:a", 0.0, LIFT)
		t.tween_callback(e.queue_free)
	m._go("menu")
