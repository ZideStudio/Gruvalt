class_name MovesEvent
extends RoomEvent
## « Répétez les mouvements » : des suites de sauts et d'accroupissements, en icônes (Icon "jump", "crouch"),
## s'affichent une à une sur le grand écran (events.moves : rounds suites de count mouvements, indicateur 1/3) ; le
## joueur les refait dans l'ordre avant la fin du
## décompte (time par suite, cumulé : le temps gagné sur l'une sert aux suivantes). Chaque mouvement réussi passe au
## vert ; une erreur, l'écran rougit et la suite en cours recommence depuis le début.

const MOVES := ["jump", "crouch"]  # mouvements suivis (Player.moved), et leur icône
const LATER := Color(0.45, 0.47, 0.5)  # mouvements à venir, après celui qu'on attend (blanc)
const MISS := 0.6  # l'écran reste rouge ce temps-là après une erreur (s)

var seq: Array[String] = []
var done := 0  # mouvements réussis de la suite en cours
var finished := 0  # suites terminées
var rounds := 1
var left := 0.0
var _miss := 0.0


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "moves"


func begin() -> void:
	rounds = maxi(int(value("rounds")), 1)
	left = value("time") * rounds
	_deal()
	w.player.moved.connect(_on_moved)


## Nouvelle suite, avec les deux mouvements au moins une fois chacun.
func _deal() -> void:
	var n := maxi(int(value("count")), 2)
	done = 0
	seq.clear()
	while not ("jump" in seq and "crouch" in seq):
		seq.clear()
		for k in n:
			seq.append(MOVES.pick_random())


func play(delta: float) -> void:
	left -= delta
	_miss -= delta
	var miss := _miss > 0.0
	var words := []
	for k in seq.size():
		var c: Color = WHITE if miss or k == done else GREEN if k < done else LATER
		words.append([seq[k], c, true])  # une icône par mouvement
	var sub := "%s  ·  %d/%d  ·  %s" % [tr("EVENT_MOVES"), finished + 1, rounds, clock(left)]
	screen("", SCREEN_RED if miss else SCREEN_BLUE, WHITE, false, sub, words)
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
	w.sfx.ui("step", -14.0)
	if done < seq.size():
		return
	finished += 1
	if finished == rounds:
		end(true)
	else:
		_deal()


func stop() -> void:
	if w.player.moved.is_connected(_on_moved):
		w.player.moved.disconnect(_on_moved)
