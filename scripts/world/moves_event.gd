class_name MovesEvent
extends RoomEvent
## « Répétez les mouvements » : une suite de sauts et d'accroupissements s'affiche sur le grand écran (events.moves :
## count) ; le joueur la refait dans l'ordre avant la fin du décompte (time). Chaque mouvement réussi passe au vert ;
## une erreur, l'écran rougit et tout recommence depuis le début.

const MOVES := {"jump": "EVENT_JUMP", "crouch": "EVENT_CROUCH"}
const LATER := Color(0.45, 0.47, 0.5)  # mouvements à venir, après celui qu'on attend (blanc)
const MISS := 0.6  # l'écran reste rouge ce temps-là après une erreur (s)

var seq: Array[String] = []
var done := 0
var left := 0.0
var _miss := 0.0


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "moves"


func begin() -> void:
	var n := maxi(int(value("count")), 2)
	while not ("jump" in seq and "crouch" in seq):  # les deux mouvements, chacun au moins une fois
		seq.clear()
		for k in n:
			seq.append(MOVES.keys().pick_random())
	left = value("time")
	w.player.moved.connect(_on_moved)


func play(delta: float) -> void:
	left -= delta
	_miss -= delta
	var miss := _miss > 0.0
	var words := []
	for k in seq.size():
		var c: Color = WHITE if miss or k == done else GREEN if k < done else LATER
		words.append([tr(MOVES[seq[k]]), c])
	screen("", SCREEN_RED if miss else SCREEN_BLUE, WHITE, false, tr("EVENT_MOVES") + "  ·  " + clock(left), words)
	if left <= 0.0:
		end(false)


func _on_moved(what: String) -> void:
	if phase != Phase.PLAY:
		return
	if what != seq[done]:
		done = 0
		_miss = MISS
		return
	done += 1
	_miss = 0.0
	w.sfx.ui("step")
	if done == seq.size():
		end(true)


func stop() -> void:
	if w.player.moved.is_connected(_on_moved):
		w.player.moved.disconnect(_on_moved)
