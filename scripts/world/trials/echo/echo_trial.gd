class_name EchoTrial
extends RoomTrial
## « Écho » : un piano géant tombe de l'extracteur (PianoModel). Il joue une phrase connue (PianoScore), découpée en
## salves, lentement ; le joueur rejoue chaque fois ce qu'il vient d'entendre en visant les touches et en cliquant, de
## n'importe où (Player.pointer). Étapes : les salves deux par deux, puis tout depuis le début (PianoScore.stages : A, B,
## AB, C, D, CD, ABCD) ; leur nombre et leur longueur dépendent du morceau et du niveau. En groupe, le même morceau pour
## tous (graine de l'épreuve commune, TrialSync). Les notes de la démo brillent (PianoModel.strike). Seul l'ordre compte. Fausse note, ou plus de wait secondes sans jouer : une erreur, la démo
## de l'étape rejoue ; au-delà de errors erreurs en tout, ou de step_errors dans une même étape, c'est perdu (le niveau 1
## pardonne beaucoup, le 3 presque rien). Toute la phrase rejouée : sa version électro part aussitôt (Music.epic, au lieu
## du jingle ; pendant un boss, elle couvre la face suivante), titre et compositeur au grand écran ; sans version
## électro, le piano rejoue la phrase en rythme, doublée à l'octave. Raté : il joue faux la marche funèbre. Pas de
## musique de fond : le piano seul (Music.silent). Niveau : celui du morceau avant celui de l'épreuve (PianoScore.pick,
## Journal.songs) : tiré dès la création, il règle salves, tempo, erreurs permises et le tableau du classement.

enum Step { DROP, LISTEN, PLAY, WIN, FAIL }

const RAY := 90.0  # portée du clic et du survol (m)
const GAP := 1.8  # silence avant chaque démo : le temps de souffler après avoir joué (s)
const SHOW := 3.5  # titre du morceau au grand écran avant « RÉUSSI », avec une version électro (s)
const GOLD := Color(1.0, 0.78, 0.2)
const KEY_GREEN := Color(0.3, 1.0, 0.4)
const KEY_RED := Color(1.0, 0.15, 0.1)
const NOTE_DB := -1.0
const OUT_OF_TUNE := 0.03  # marche funèbre : chaque note un peu fausse (± part de hauteur)
const FLASH := 0.8  # écran rouge après une fausse note (s)
const SPOT := Color(1.0, 0.93, 0.8)

var piano: PianoModel
var score: PianoScore
var step := Step.DROP
var stages: Array[Vector2i] = []  # étapes : notes de x (compris) à y (exclu)
var stage := 0
var errors := 0  # erreurs en tout
var stage_errors := 0  # erreurs dans l'étape en cours
var played := 0  # notes justes rejouées dans l'étape
var left := 0.0  # temps restant de l'étape (s)
var _first_end := 0.0  # fin de la première note de la démo (horloge _clock) : le repère s'efface
var _queue: Array = []  # notes à jouer : [instant (s), note, couleur, tenue (s), fausse]
var _clock := 0.0
var _flash := 0.0
var _epic: Resource  # version électro, chargée d'avance : elle part sur la dernière note
var _ending := false  # vraie fin (gagnée, perdue, console) : le piano remonte ; étage reconstruit : il disparaît avec lui
var _song := 0  # numéro du morceau (console), 0 : au hasard
var _shared := -1  # graine commune du groupe (TrialSync), -1 : aucune
var _won_at := 0.0  # s de jeu à la dernière note juste (avant la version électro) : le classement


func _init(world: MineFloor, lvl: int, song := 0, shared := -1) -> void:
	super(world, lvl)
	kind = "echo"
	dim = 0.25
	_song = song
	_shared = shared
	var j := GameState.journal
	score = PianoScore.pick(level, _shared, _song, j.replay, j.songs)
	level = score.level  # niveau du morceau : salves, tempo, erreurs et tableau du classement (Trials.start)


func begin() -> void:
	stages = score.stages()
	if ResourceLoader.exists(score.epic):
		_epic = load(score.epic)
	var at := w.level.to_local(w.extractor.global_position)
	piano = PianoModel.new()
	piano.position = Vector3(at.x, 0.0, at.z)
	piano.rotation.y = randf_range(-0.04, 0.04)  # rien n'est parfaitement aligné
	add_child(piano)
	piano.build(w)
	piano.drop(_landed)
	var spot := SpotLight3D.new()  # la scène : une douche de lumière chaude sur le piano
	spot.light_color = SPOT
	spot.light_energy = 2.2
	spot.spot_range = MineFloor.HEIGHT + 4.0
	spot.spot_angle = 32.0
	spot.light_volumetric_fog_energy = 0.0
	spot.light_cull_mask = MineFloor.ROOM_LIGHTS
	spot.position = Vector3(at.x, MineFloor.HEIGHT - 1.2, at.z - 1.0)
	spot.rotation.x = -PI / 2.0
	add_child(spot)
	w.player.pointer = _click
	w.hud.cue.color = GOLD
	w.hud.cue.point(_first_key)
	w.music.silent = true  # le piano seul, sans musique de fond


func _landed() -> void:
	w.player.shake(0.6)
	w.sfx.at("land", piano.global_position + Vector3.UP, 4.0, 0.05)
	_listen()


## La démo de l'étape en cours, après un silence.
func _listen(delay := GAP) -> void:
	step = Step.LISTEN
	_queue.clear()
	_clock = 0.0
	played = 0
	var t := delay
	var tempo := value("tempo")
	var s := stages[stage]
	_first_end = t + score.seconds(s.x, tempo)
	for i in range(s.x, s.y):
		var d := score.seconds(i, tempo)
		_queue.append([t, score.notes[i], GOLD, minf(d * 0.9, 0.5), false])
		t += d
	left = t


func play(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	if step == Step.DROP:
		BlockFall.repel(w, 4.4 * PianoModel.SIZE, 4.0, delta)  # personne sous le piano qui tombe
	else:
		piano.hover(_aim() if step == Step.PLAY else -1)
	_clock += delta
	while not _queue.is_empty() and _queue[0][0] <= _clock:
		var n: Array = _queue.pop_front()
		piano.strike(n[1], n[2], n[3], true)
		w.sfx.at("note_%d" % n[1], piano.at(n[1]), NOTE_DB, OUT_OF_TUNE if n[4] else 0.0)
	match step:
		Step.LISTEN:
			if _clock >= left:
				step = Step.PLAY
				left = value("wait")
		Step.PLAY:
			left -= delta
			if left <= 0.0:
				_miss()
		Step.WIN, Step.FAIL:
			left -= delta
			if left <= 0.0:
				end(step == Step.WIN)
				return
	_board()


func _board() -> void:
	var status := tr("TRIAL_ECHO_ROUND") % [stage + 1, stages.size()] + "  ·  " + tr("TRIAL_ECHO_TRIES") % [errors, int(value("errors"))]
	match step:
		Step.DROP, Step.LISTEN:
			screen(tr("TRIAL_ECHO_LISTEN"), SCREEN_BLUE, WHITE, false, status)
		Step.PLAY:
			var s := stages[stage]
			var sub := "%d / %d  ·  %s  ·  %s" % [played, s.y - s.x, tr("TRIAL_ECHO_TRIES") % [errors, int(value("errors"))], clock(left)]
			if _flash > 0.0:
				screen(tr("TRIAL_ECHO_WRONG"), SCREEN_RED, WHITE, false, sub)
			else:
				screen(tr("TRIAL_ECHO_PLAY"), SCREEN_ORANGE, WHITE, false, sub)
		Step.WIN:
			screen(tr(score.title), SCREEN_GREEN, WHITE, false, score.composer)
		Step.FAIL:
			screen(tr("TRIAL_ECHO_FUNERAL"), SCREEN_RED, WHITE, false, "Frédéric Chopin")


## Repère de la première note de la démo, le temps qu'elle se joue : le joueur sait où regarder.
func _first_key() -> Variant:
	if phase != Phase.PLAY or step != Step.LISTEN or _clock >= _first_end or not is_instance_valid(piano):
		return null
	var m := score.notes[stages[stage].x]
	return piano.keys[m].global_position if piano.keys.has(m) else null


## Touche visée (numéro MIDI), -1 : aucune.
func _aim() -> int:
	var cam := w.player.cam
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * RAY, 1)
	var hit := w.player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider.has_meta("piano_key"):
		return -1
	return int(hit.collider.get_meta("piano_key"))


func _click() -> void:
	if phase != Phase.PLAY or step != Step.PLAY:
		return
	var m := _aim()
	if m < 0:
		return
	var s := stages[stage]
	var want := score.notes[s.x + played]
	piano.strike(m, KEY_GREEN if m == want else KEY_RED, 0.25)
	w.sfx.at("note_%d" % m, piano.at(m), NOTE_DB)
	if m != want:
		_miss()
		return
	played += 1
	left = value("wait")
	if s.x + played < s.y:
		return
	stage += 1
	stage_errors = 0
	if stage >= stages.size():
		_win()
	else:
		_listen()


## Fausse note, ou attente trop longue : une erreur ; trop en tout ou dans l'étape, c'est perdu ; sinon la démo rejoue.
func _miss() -> void:
	w.sfx.ui("error", -4.0)
	errors += 1
	stage_errors += 1
	_flash = FLASH
	if errors > int(value("errors")) or stage_errors > int(value("step_errors")):
		_fail()
	else:
		_listen(GAP + 0.4)


## Classement (TrialScore) : réussi, le temps jusqu'à la dernière note ; raté, les étapes réussies.
func result() -> Vector2:
	return Vector2(_won_at, 0.0) if won else Vector2(stage, 0.0)


func _win() -> void:
	step = Step.WIN
	_won_at = t
	w.music.silent = false
	w.player.pointer = Callable()
	_queue.clear()
	_clock = 0.0
	if _epic:
		quiet_win = true  # sa version électro tient lieu de jingle
		w.music.epic(score.epic)
		left = SHOW
		return
	var t := 0.4  # pas de version électro : la phrase entière, en rythme, doublée à l'octave
	for i in score.notes.size():
		var m := score.notes[i]
		var d := score.seconds(i)
		_queue.append([t, m, KEY_GREEN, minf(d * 0.9, 0.45), false])
		_queue.append([t, m + 12 if m + 12 <= PianoScore.HIGH else m - 12, KEY_GREEN, minf(d * 0.9, 0.45), false])
		t += d
	left = t + 1.0


func _fail() -> void:
	step = Step.FAIL
	w.player.pointer = Callable()
	var march := PianoScore.fail()
	_queue.clear()
	_clock = 0.0
	var t := 0.5
	for i in march.notes.size():
		var d := march.seconds(i)
		_queue.append([t, march.notes[i], KEY_RED, minf(d * 0.9, 0.6), true])
		t += d
	left = t + 0.8


func end(win: bool) -> void:
	if phase == Phase.PLAY and score:
		_remember(win)
	_ending = true
	super(win)


## Morceau raté sans avoir jamais été réussi : rejoué à la prochaine épreuve seule (en commune, le morceau de tous) ;
## réussi une fois, un échec ne le fait plus revenir. Un morceau en attente le reste après une épreuve commune.
func _remember(win: bool) -> void:
	var j := GameState.journal
	var pending := j.replay
	if win:
		j.found["won:echo:" + score.id] = true
		j.songs[score.id] = maxi(int(j.songs.get(score.id, 0)), level)
		if errors == 0:  # exploit « Virtuose »
			j.record("echo_clean")
	j.replay = "" if j.found.has("won:echo:" + score.id) else score.id
	if _shared >= 0 and not pending.is_empty() and pending != score.id:
		j.replay = pending


func stop() -> void:
	w.hud.cue.point(Callable())
	if w.player.pointer == _click:
		w.player.pointer = Callable()
	w.music.silent = false
	_queue.clear()
	if is_instance_valid(piano):
		piano.hover(-1)
		if _ending and not exiting:
			piano.retreat()
