class_name MovesTrial
extends RoomTrial
## « Répétez les mouvements » : des suites de sauts et d'accroupissements, en icônes (Icon "jump", "crouch"),
## s'affichent une à une sur le grand écran (trials.moves : rounds suites de count mouvements, indicateur 1/3) ; le
## joueur les refait dans l'ordre avant la fin du
## décompte (time par suite, cumulé : le temps gagné sur l'une sert aux suivantes). Chaque mouvement réussi passe au
## vert ; une erreur, l'écran rougit et la suite en cours recommence depuis le début. Chaque icône a son nom dessous.
## Le joueur qui ne s'accroupit jamais quand on l'attend revoit la carte de l'accroupi (InfoTips), sans pouvoir la
## passer : elle se complète dès qu'il s'accroupit.

const MOVES := ["jump", "crouch"]  # mouvements suivis (Player.moved), et leur icône
const LATER := Color(0.45, 0.47, 0.5)  # mouvements à venir, après celui qu'on attend (blanc)
const MISS := 0.6  # l'écran reste rouge ce temps-là après une erreur (s)
const STUCK := 5.0  # temps cumulé à attendre un accroupi, sans s'être jamais accroupi, avant la carte d'aide (s)

var seq: Array[String] = []
var done := 0  # mouvements réussis de la suite en cours
var finished := 0  # suites terminées
var rounds := 1
var left := 0.0
var _miss := 0.0
var _crouched := false  # le joueur s'est accroupi au moins une fois pendant l'épreuve
var _stuck := 0.0
var _help := {}  # carte de l'accroupi, une fois montrée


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
			seq.append(share.any(MOVES))  # en groupe : les mêmes suites pour tous (TrialShare)


func play(delta: float) -> void:
	left -= delta
	_miss -= delta
	var miss := _miss > 0.0
	if not _crouched and seq[done] == "crouch":
		_stuck += delta
		if _stuck >= STUCK and _help.is_empty():
			_help = InfoTips.card(w, "crouch")
			_help.time = 0.0  # jusqu'à ce qu'il s'accroupisse
			_help.skip = false
			w.hud.info.push(_help)
	var words := []
	for k in seq.size():
		var c: Color = WHITE if miss or k == done else GREEN if k < done else LATER
		words.append([seq[k], c, true, tr("MOVE_" + seq[k].to_upper())])  # une icône par mouvement, son nom dessous
	var sub := "%s  ·  %d/%d  ·  %s" % [tr("TRIAL_MOVES"), finished + 1, rounds, clock(left)]
	screen("", SCREEN_RED if miss else SCREEN_BLUE, WHITE, false, sub, words)
	if left <= 0.0:
		end(false)


func _on_moved(what: String) -> void:
	if phase != Phase.PLAY:
		return
	if what == "crouch" and not _crouched:
		_crouched = true
		if not _help.is_empty():
			w.hud.info.complete(_help)
	if what != seq[done]:
		done = 0
		_miss = MISS
		return
	done += 1
	_miss = 0.0
	w.sfx.ui("click", -6.0)  # court : les mouvements s'enchaînent vite
	if done < seq.size():
		return
	finished += 1
	if finished == rounds:
		end(true)
	else:
		_deal()


## Classement (TrialScore) : réussie, le temps mis ; ratée, les suites faites, puis les mouvements de la suivante.
func result() -> Vector2:
	return Vector2(play_time, 0.0) if won else Vector2(finished, done)


func stop() -> void:
	if not _help.is_empty() and not _help.done:
		w.hud.info.drop(_help)
	if w.player.moved.is_connected(_on_moved):
		w.player.moved.disconnect(_on_moved)
