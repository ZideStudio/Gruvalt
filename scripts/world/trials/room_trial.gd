class_name RoomTrial
extends Node3D
## Déroulé commun d'une épreuve de salle (Trials) : d'abord la grille s'effondre bloc après bloc (PREP), puis alarme, lumières de la salle presque éteintes (plafond à dim de
## son intensité), gyrophares de l'extracteur allumés, ascenseur hors tension ; « ÉPREUVE » et le nom de l'épreuve
## clignotent en grand sur le grand écran, puis ses règles (RULES) tant qu'elle n'a jamais été réussie, puis l'épreuve (sous-classes : begin, play, stop, qui appellent end) sur sa
## musique (Music.trial), puis « RÉUSSI » ou « ÉCHEC » et leur jingle ; la musique habituelle reprend 5 s après. Gagné : reward_share du prix du prochain étage
## à débloquer, arrondi à un compte rond ; perdu : il ne reste que lose_keep de l'argent. L'accueil du grand écran anime
## le gain ou la perte, comme la récompense d'un boss. Les LED de derrière l'écran prennent toujours la couleur de son
## fond. Nœud de l'étage, en coordonnées de l'étage : il disparaît avec lui. Pendant un boss (boss), ni gain ni perte :
## il dit seulement s'il est réussi (ended), et le boss garde l'ascenseur hors tension. Les deux collecteurs (vente et
## stockage) sont coupés le temps de l'épreuve : ils n'avalent pas les pépites de l'épreuve. Chaque épreuve part
## d'une salle nette (sweep) : grille effondrée bloc après bloc, pépites du sol en poussière ; à la fin, ce qui reste
## de la grille (dalle d'une épreuve) s'effondre de même.

const ORANGE := Color(1.0, 0.48, 0.06)
const GREEN := Color(0.25, 1.0, 0.4)
const WHITE := Color(1.0, 1.0, 1.0)
const SCREEN_ORANGE := Color(0.72, 0.3, 0.02)
const SCREEN_GREEN := Color(0.05, 0.55, 0.16)
const SCREEN_RED := Color(0.66, 0.04, 0.03)
const SCREEN_BLUE := Color(0.05, 0.13, 0.45)
const BLINK := 0.25  # alternance des couleurs de l'écran (s)
const INTRO := 3.5  # « ÉPREUVE » et le nom de l'épreuve (s)
const RULES := 6.0  # ses règles, tant qu'elle n'a jamais été réussie (s)
const OUTRO := 3.0  # « RÉUSSI » ou « ÉCHEC » (s)
const HUSH := 5.0  # silence après le jingle de fin, avant que la musique habituelle ne reprenne (s)
const TITLES := {"fill": "TRIAL_NAME_FILL", "colors": "TRIAL_NAME_COLORS", "moves": "TRIAL_NAME_MOVES",
	"pressure": "TRIAL_NAME_PRESSURE", "targets": "TRIAL_NAME_TARGETS", "dino": "TRIAL_NAME_DINO",
	"rain": "TRIAL_NAME_RAIN", "freeze": "TRIAL_NAME_FREEZE", "anomaly": "TRIAL_NAME_ANOMALY", "echo": "TRIAL_NAME_ECHO", "lasers": "TRIAL_NAME_LASERS", "flight": "TRIAL_NAME_FLIGHT", "gas": "TRIAL_NAME_GAS", "stealth": "TRIAL_NAME_STEALTH", "flood": "TRIAL_NAME_FLOOD"}
const GLOOM := 0.03  # plafond pendant un noir : on devine à peine les murs (le panneau EXIT reste allumé)

enum Phase { PREP, INTRO, RULES, PLAY, OUTRO, RANK, DONE }

signal ended(won: bool)  ## résultat affiché, salle rendue (boss)

var w: MineFloor
var kind := ""  # clé de l'épreuve dans balance.json (trials)
var level := 1  # difficulté, de 1 à 3
var phase := Phase.PREP
var t := 0.0  # temps écoulé dans la phase (s)
var won := false
var stake := 0.0  ## gain ou perte, fixé à la fin du jeu (end) : montré au classement, versé à _finish
var boss := false  # entre deux faces d'un boss (Trials.for_boss)
var dim := 0.1  # intensité du plafond pendant l'épreuve : on y voit un peu
var exiting := false  # l'étage disparaît (console, sauvegarde changée) : stop() sans animation de fin
var quiet_win := false  # réussie, sans le jingle : l'épreuve joue sa propre musique de succès (Écho)
var lights: RoomLights
var share := TrialShare.new()  ## hasard de l'épreuve, graine commune et repère en groupe (Trials.start)
var venue: TrialRoom  ## la salle : noirs de bascule, poussière, collecteurs
var ranking: TrialRanking  ## classement de l'épreuve commune synchrone (repère), sinon null
var play_time := 0.0  ## s jouées (PLAY), à la fin
var _shown := ""  # dernier état de l'écran appliqué
var _led := Color(0, 0, 0, 0)  # couleur actuelle des LED de derrière l'écran


func _init(world: MineFloor, lvl: int) -> void:
	w = world
	level = lvl
	venue = TrialRoom.new(self)


func _ready() -> void:
	lights = RoomLights.new(w)
	if share.key != 0:
		ranking = TrialRanking.new()
		ranking.setup(share.key, kind, w.holos.test)
		add_child(ranking)
	if is_instance_valid(w.terminal) and w.terminal.view:
		w.terminal.view.leave()  # devant le terminal : la vue revient au joueur, qui voit l'épreuve venir
	var crumbling := w.blocks.crumble()  # avant l'alerte : la grille s'effondre d'abord (PREP)
	venue.dust(false)  # et les pépites du sol avec elle, même celles qui volent encore
	if crumbling == 0 and not share.synced:  # synchrone : PREP dure toujours autant, chez tous
		_alert()


## Alerte : salle éteinte, gyrophares, ascenseur et collecteurs coupés, alarme ; « ÉPREUVE » sur le grand écran.
func _alert() -> void:
	_next(Phase.INTRO)
	w.music.stop_epic()  # la version électro d'un Écho réussi s'efface en fondu
	lights.power(false)
	if dim > 0.0:
		lights.dim(dim)
	w.extractor.alarm(true)
	w.elevator.set_powered(false)
	venue.collectors(false)
	w.sfx.ui("alarm", -4.0)


## Réglage de l'épreuve à sa difficulté (balance.json : trials.<kind>.<key>).
func value(key: String) -> float:
	return Economy.trial_value(kind, key, level)


## Les pépites du sol et celles du joueur (mains, seau, inventaire) partent en poussière : l'épreuve part de rien
## (les pépites viennent de la dalle qu'elle largue).
func wipe() -> void:
	venue.dust(true)
	w.player.held.clear()
	GameState.inventory = {}
	GameState.bucket = {}
	GameState.items()


## Salle nette, au départ de chaque épreuve : la grille s'est effondrée avant l'alerte (PREP ; ici, ce qui serait
## revenu depuis), les pépites du sol partent en poussière, le joueur garde les siennes. La grille revient pleine au
## largage retenu, après l'épreuve.
func sweep() -> void:
	w.blocks.crumble()
	venue.dust(false)


## Noir pendant dark s, swap au milieu ; back : lumière rendue ensuite, sinon c'est _finish qui rallume (TrialRoom).
func blackout(swap: Callable, dark := 0.6, back := true) -> void:
	venue.blackout(swap, dark, back)


## Décor de l'épreuve défait dans le noir, juste avant la fin de l'écran de résultat (TrialRoom).
func undo_at_end(swap: Callable, dark := 0.6) -> void:
	venue.undo_at_end(swap, dark)


## Lumières de l'épreuve, après un noir : le plafond à dim.
func relight() -> void:
	if dim > 0.0:
		lights.dim(dim)


## Repère de l'épreuve commune dans nos poses (TrialSync.tag ; DONE une fois le résultat affiché), 0 : aucun.
func tag() -> int:
	if share.key == 0 or phase == Phase.DONE:
		return 0
	return share.key | (TrialSync.DONE if phase > Phase.PLAY else 0)


## Résultat pour le classement d'une épreuve commune (TrialScore : x, le principal ; y, le départage) : par défaut, le
## temps joué.
func result() -> Vector2:
	return Vector2(play_time, 0.0)


## L'épreuve commence (après l'alerte).
func begin() -> void:
	pass


## Chaque image de l'épreuve.
func play(_delta: float) -> void:
	pass


## L'épreuve s'arrête (gagnée, perdue, ou étage reconstruit).
func stop() -> void:
	pass


## Console : gagnée sur-le-champ, même pendant l'alerte (sans avoir commencé) ; puis le déroulé habituel.
func skip() -> void:
	if phase == Phase.PREP:
		_alert()
	if phase == Phase.INTRO or phase == Phase.RULES:
		_next(Phase.PLAY)
	end(true)


## Fin de l'épreuve.
func end(win: bool) -> void:
	if phase != Phase.PLAY:
		return
	won = win
	play_time = t
	stake = TrialScore.stake(win)
	if ranking:
		ranking.mine(win, result(), stake)  # avant stop() : l'épreuve sait encore où en était le joueur
	GameState.journal.find("trial:" + kind)
	if win:
		GameState.journal.found["won:" + kind] = true  # réussie une fois : ses règles ne s'affichent plus
	if win and not boss:
		GameState.journal.record("trial", kind)
	stop()
	w.blocks.crumble()  # ce qui reste d'une dalle de l'épreuve
	_next(Phase.OUTRO)
	w.music.trial = ""
	w.music.hush(HUSH)
	if not (win and quiet_win):
		w.sfx.ui("trial_won" if win else "trial_lost", -2.0)


func _process(delta: float) -> void:
	if phase == Phase.DONE:
		return
	t += delta
	var odd := floori(t / BLINK) % 2 == 1
	match phase:
		Phase.PREP:
			if t >= BlockDamage.CRUMBLE:
				_alert()
		Phase.INTRO:
			screen(tr("TRIAL_TITLE") + "\n" + tr(TITLES[kind]), SCREEN_ORANGE, WHITE, odd)
			if t >= INTRO:
				if GameState.journal.found.has("won:" + kind) and not share.synced:  # synchrone : même durée pour tous
					_play()
				else:
					_next(Phase.RULES)
		Phase.RULES:
			screen(tr(TITLES[kind]), SCREEN_BLUE, WHITE, false, tr("TRIAL_RULES_" + kind.to_upper()), [], true)
			if t >= RULES:
				_play()
		Phase.PLAY:
			play(delta)
		Phase.OUTRO:
			screen(tr("TRIAL_WON") if won else tr("TRIAL_LOST"), SCREEN_GREEN if won else SCREEN_RED, WHITE, odd)
			if t >= OUTRO:
				if ranking and ranking.others() > 0:
					_rank()
				else:
					_finish()
		Phase.RANK:
			ranking.step(delta)
			if ranking.over():
				ranking.record()
				_finish()


## Classement (épreuve commune, d'autres y étaient) : la salle reste éteinte, l'écran revient (noir de fin compris),
## sans gyrophares ; la fin (_finish) attend qu'il se termine ou que le joueur passe.
func _rank() -> void:
	_next(Phase.RANK)
	venue.set_on(false)
	w.extractor.alarm(false)
	w.board.leds(false)
	w.board.show_ranking(ranking)


## L'épreuve commence : sa musique, la salle nette, puis la sous-classe.
func _play() -> void:
	_next(Phase.PLAY)
	w.music.trial = kind
	sweep()
	begin()


func _next(p: Phase) -> void:
	phase = p
	t = 0.0


## Grand écran : fond bg et texte fg, inversés si swap ; sous-titre, mots colorés (BoardAlert). Les LED de derrière
## prennent la couleur du fond au même instant. Rien n'est repeint tant que rien ne change.
func screen(text: String, bg: Color, fg: Color, swap := false, sub := "", words := [], long := false) -> void:
	var key := "%s|%s|%s|%s|%s|%s|%s" % [text, sub, swap, bg.to_html(), fg.to_html(), str(words), long]
	if key == _shown:
		return
	_shown = key
	var back := fg if swap else bg
	w.board.show_alert(text, back, bg if swap else fg, sub, words, long)
	if back != _led:
		_led = back
		w.board.leds(true, back)


## Secondes restantes, à afficher.
static func clock(left: float) -> String:
	return "%d s" % ceili(maxf(left, 0.0))


## Gain ou perte, salle rendue à la normale, puis le largage retenu.
func _finish() -> void:
	phase = Phase.DONE
	venue.set_on(false)
	venue.collectors(true)
	if boss:
		lights.power(true)
		w.extractor.alarm(false)
		w.elevator.hold(false)
		ended.emit(won)
		queue_free()
		return
	var before := GameState.money
	GameState.money = maxf(before + stake, 0.0)
	GameState.save_game()
	w.board.leds(false)
	w.board.show_status(GameState.money - before, before, "TRIAL_REWARD" if won else "TRIAL_PENALTY")
	lights.power(true)
	w.extractor.alarm(false)
	w.elevator.hold(false)
	w.elevator.set_powered(true)
	w.blocks.resume()
	queue_free()


## Étage reconstruit pendant l'épreuve (console, sauvegarde changée) : l'ascenseur revient sous tension.
func _exit_tree() -> void:
	exiting = true
	w.music.trial = ""
	venue.set_on(false)
	if phase == Phase.DONE:
		return
	venue.collectors(true)
	if phase == Phase.PLAY:
		stop()
	w.elevator.hold(false)
	w.elevator.set_powered(true, false)
