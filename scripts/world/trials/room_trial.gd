class_name RoomTrial
extends Node3D
## Déroulé commun d'une épreuve de salle (Trials) : d'abord la grille s'effondre bloc après bloc (PREP), puis alarme, lumières de la salle presque éteintes (plafond à dim de
## son intensité), gyrophares de l'extracteur allumés, ascenseur hors tension ; « ÉPREUVE » et le nom de l'épreuve
## clignotent en grand sur le grand écran, puis ses règles (RULES) tant qu'elle n'a jamais été réussie, puis l'épreuve (sous-classes : begin, play, stop, qui appellent end, ou fail : en groupe, le perdant joue jusqu'au bout) sur sa
## musique (Music.trial), puis « RÉUSSI » ou « ÉCHEC » et leur jingle ; la musique habituelle reprend 5 s après. Gagné : reward_share du prix du prochain étage
## à débloquer, arrondi à un compte rond ; perdu : il ne reste que lose_keep de l'argent. L'accueil du grand écran anime
## le gain ou la perte, comme la récompense d'un boss. Les LED de derrière l'écran prennent toujours la couleur de son
## fond. Nœud de l'étage, en coordonnées de l'étage : il disparaît avec lui. Pendant un boss (boss), ni gain ni perte :
## il dit seulement s'il est réussi (ended), et le boss garde l'ascenseur hors tension. Les deux collecteurs (vente et
## stockage) sont coupés le temps de l'épreuve : ils n'avalent pas les pépites de l'épreuve. Chaque épreuve part
## d'une salle nette (sweep) : grille effondrée bloc après bloc, pépites du sol en poussière ; à la fin, ce qui reste
## de la grille (dalle d'une épreuve) s'effondre de même. En frénésie (rush), la suivante part aussitôt la fin de celle-ci,
## la salle rendue seulement après la dernière.

const ORANGE := Color(1.0, 0.48, 0.06)
const GREEN := Color(0.25, 1.0, 0.4)
const WHITE := Color(1.0, 1.0, 1.0)
const SCREEN_ORANGE := Color(0.72, 0.3, 0.02)
const SCREEN_GREEN := Color(0.05, 0.55, 0.16)
const SCREEN_RED := Color(0.66, 0.04, 0.03)
const SCREEN_BLUE := Color(0.05, 0.13, 0.45)
const RULES_LED := Color(0.07, 0.07, 0.08)  # LED de derrière l'écran, le temps des règles
const BLINK := 0.25  # alternance des couleurs de l'écran (s)
const INTRO := 3.5  # « ÉPREUVE » et le nom de l'épreuve (s)
const RULES := 6.0  # ses règles, tant qu'elle n'a jamais été réussie (s)
const OUTRO := 3.0  # « RÉUSSI » ou « ÉCHEC » (s)
const HUSH := 5.0  # silence après le jingle de fin, avant que la musique habituelle ne reprenne (s)
const TITLES := {"fill": "TRIAL_NAME_FILL", "colors": "TRIAL_NAME_COLORS", "moves": "TRIAL_NAME_MOVES",
	"pressure": "TRIAL_NAME_PRESSURE", "targets": "TRIAL_NAME_TARGETS", "dino": "TRIAL_NAME_DINO",
	"rain": "TRIAL_NAME_RAIN", "freeze": "TRIAL_NAME_FREEZE", "anomaly": "TRIAL_NAME_ANOMALY", "echo": "TRIAL_NAME_ECHO", "lasers": "TRIAL_NAME_LASERS", "flight": "TRIAL_NAME_FLIGHT", "gas": "TRIAL_NAME_GAS", "stealth": "TRIAL_NAME_STEALTH", "flood": "TRIAL_NAME_FLOOD", "sort": "TRIAL_NAME_SORT", "cube": "TRIAL_NAME_CUBE"}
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
var rush := Vector2i.ZERO  # rang et nombre d'épreuves de la frénésie (BossFrenzy, TrialFrenzy), nul : épreuve seule
var cost := 1.0  ## part de la pénalité d'un échec (TrialFrenzy)
var dim := 0.1  # intensité du plafond pendant l'épreuve : on y voit un peu
var sight := false  # exige d'y voir clair : en boss, le plafond reprend les couleurs d'origine de la salle, à pleine intensité
var origin: RoomLights  # lumières du boss (BossTrial), créées avant qu'il ne teinte la salle ; null : hors boss
var exiting := false  # l'étage disparaît (console, sauvegarde changée) : stop() sans animation de fin
var quiet_win := false  # réussie, sans le jingle : l'épreuve joue sa propre musique de succès (Écho)
var lights: RoomLights
var share := TrialShare.new()  ## hasard de l'épreuve, graine commune et repère en groupe (Trials.start)
var venue: TrialRoom  ## la salle : noirs de bascule, poussière, collecteurs
var ranking: TrialRanking  ## classement de l'épreuve commune synchrone (repère), sinon null
var peers := TrialPeers.new()  ## ce que l'épreuve dit des autres aux hologrammes, et de nous au réseau (tri en rond)
var group := false  ## bonus de groupe (trials.group_bonus, group_relief) : au moins un autre à la même épreuve
var play_time := 0.0  ## s jouées (PLAY), à la fin (à l'échec : fail)
var failed := false  ## perdu en épreuve commune classée, il joue encore jusqu'à la fin (fail)
var _score := Vector2.ZERO  # résultat du classement, figé à la fin du jeu ou à l'échec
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
		ranking.setup(share.key, kind, w.holos.test, w.trials.sync.bots)
		add_child(ranking)
	if is_instance_valid(w.terminal) and w.terminal.view:
		w.terminal.view.leave()  # devant le terminal : la vue revient au joueur, qui voit l'épreuve venir
	var crumbling := w.blocks.crumble()  # avant l'alerte : la grille s'effondre d'abord (PREP)
	venue.dust(false)  # et les pépites du sol avec elle, même celles qui volent encore
	if crumbling == 0 and (not share.synced or rush.x > 1):  # synchrone : PREP dure toujours autant, chez tous (suite d'une frénésie : grille déjà vide)
		_alert()


## Alerte : salle éteinte, gyrophares, ascenseur et collecteurs coupés, alarme ; « ÉPREUVE » sur le grand écran.
func _alert() -> void:
	_next(Phase.INTRO)
	w.music.stop_epic()  # la version électro d'un Écho réussi s'efface en fondu
	lights.power(false)
	light()
	w.extractor.alarm(true)
	venue.clear_cabin()
	w.elevator.set_powered(false)
	venue.collectors(false)
	w.sfx.ui("alarm", -4.0)


## Réglage de l'épreuve à sa difficulté (balance.json : trials.<kind>.<key>).
func value(key: String) -> float:
	return Economy.trial_value(kind, key, level)


## Noir pendant dark s, swap au milieu ; back : lumière rendue ensuite, sinon c'est _finish qui rallume (TrialRoom).
func blackout(swap: Callable, dark := 0.6, back := true) -> void:
	venue.blackout(swap, dark, back)


## Décor de l'épreuve défait dans le noir, juste avant la fin de l'écran de résultat (TrialRoom).
func undo_at_end(swap: Callable, dark := 0.6) -> void:
	venue.undo_at_end(swap, dark)


## Lumières de l'épreuve, après un noir : le plafond à dim.
func relight() -> void:
	light()


## Le plafond à dim ; en boss, une épreuve qui exige d'y voir clair (sight) l'a aux couleurs d'origine, à fond.
func light() -> void:
	if sight and origin != null:
		lights.dim(1.0, origin)
	elif dim > 0.0:
		lights.dim(dim)


## Repère de l'épreuve commune dans nos poses (TrialSync.tag ; DONE une fois le résultat affiché), 0 : aucun.
func tag() -> int:
	if share.key == 0 or phase == Phase.DONE:
		return 0
	return share.key | (TrialSync.DONE if phase > Phase.PLAY else 0)


## Épreuve commune perdue : avant sa fin (fail : on joue encore), ou à sa fin.
func out() -> bool:
	return tag() != 0 and (failed or (phase > Phase.PLAY and not won))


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
	_cut(true)


## Boss fui (BossFlee) : ratée sur-le-champ, de même ; déjà finie, elle suit son cours.
func abort() -> void:
	_cut(false)


func _cut(win: bool) -> void:
	if phase == Phase.PREP:
		_alert()
	if phase == Phase.INTRO or phase == Phase.RULES:
		_next(Phase.PLAY)
	end(win)


## Perdu avant la fin (vies, touché, noyé, mauvais bloc…) ; vrai si l'épreuve s'arrête. Seul : la fin. En épreuve
## commune classée, avec d'autres : résultat figé (perdu), mais le joueur joue encore jusqu'à la fin de l'épreuve (end :
## temps écoulé ou but atteint, sans rien y changer), pour finir en même temps que les autres.
func fail() -> bool:
	if phase != Phase.PLAY:
		return true
	if not ranking or ranking.others() == 0:
		end(false)
		return true
	if not failed:
		failed = true
		_settle(false)
		w.board.set_lost(true)
		w.sfx.ui("trial_lost", -2.0)
	return false


## Fin de l'épreuve (après un échec en groupe, toujours perdue).
func end(win: bool) -> void:
	if phase != Phase.PLAY:
		return
	if not failed:
		_settle(win)
	if ranking:
		ranking.mine(won, _score, stake)
	GameState.journal.trial_done(kind, won, boss, share.common >= 0)
	Telemetry.note("trial", {"do": "end", "kind": kind, "lvl": level, "boss": boss, "common": share.common >= 0,
		"rush": [rush.x, rush.y], "won": won, "s": snappedf(play_time, 0.1), "stake": 0.0 if boss else snappedf(stake, 0.01)})
	stop()
	w.board.set_lost(false)
	w.blocks.crumble()  # ce qui reste d'une dalle de l'épreuve
	_next(Phase.OUTRO)
	w.music.trial = ""
	w.music.hush(HUSH)
	if not (won and quiet_win) and not failed:
		w.sfx.ui("trial_won" if won else "trial_lost", -2.0)


## Résultat arrêté : gagné ou non, temps joué, gain ou perte, score (avant stop() : l'épreuve sait encore où en était
## le joueur).
func _settle(win: bool) -> void:
	won = win
	play_time = t
	group = ranking != null and ranking.others() > 0
	stake = TrialScore.stake(win, group) * (1.0 if win else cost)
	_score = result()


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
			if rush.y > 0:
				screen(tr("TRIAL_RUSH") % [rush.x, rush.y] + "\n" + tr(TITLES[kind]), SCREEN_RED, WHITE, false, "", [], true)
			else:
				screen(tr("TRIAL_TITLE") + "\n" + tr(TITLES[kind]), SCREEN_ORANGE, WHITE, odd)
			if t >= INTRO:  # synchrone : les règles pour tous dès qu'un participant en a besoin, sinon pour personne
				if GameState.journal.found.has("won:" + kind) and not (ranking and ranking.needs_rules()):
					_play()
				else:
					_next(Phase.RULES)
					w.board.show_rules(tr("TRIAL_RULES_" + kind.to_upper()), tr(TITLES[kind]))
					w.board.leds(true, RULES_LED)
					_led = RULES_LED
		Phase.RULES:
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
	venue.sweep()
	begin()
	Telemetry.note("trial", {"do": "start", "kind": kind, "lvl": level, "boss": boss, "common": share.common >= 0, "rush": [rush.x, rush.y]})


func _next(p: Phase) -> void:
	phase = p
	t = 0.0


## Grand écran : fond bg et texte fg, inversés si swap ; sous-titre, mots colorés (BoardAlert). Les LED de derrière
## prennent la couleur du fond au même instant. Rien n'est repeint tant que rien ne change.
func screen(text: String, bg: Color, fg: Color, swap := false, sub := "", words := [], fast := false) -> void:
	var key := "%s|%s|%s|%s|%s|%s|%s" % [text, sub, swap, bg.to_html(), fg.to_html(), str(words), fast]
	if key == _shown:
		return
	_shown = key
	var back := fg if swap else bg
	w.board.show_alert(text, back, bg if swap else fg, sub, words, fast)
	if fast:
		BoardAlert.slam(w.board)
	if back != _led:
		_led = back
		w.board.leds(true, back)


## Secondes restantes, à afficher.
static func clock(left: float) -> String:
	return "%d s" % ceili(maxf(left, 0.0))


## Salle rendue à la normale ; hors boss, gain ou perte, puis le largage retenu (TrialRoom.finish), ou l'épreuve
## suivante de la frénésie.
func _finish() -> void:
	phase = Phase.DONE
	if not boss:  # Registre › Carrière, sauvegardée au versement (TrialRoom.finish)
		var rows := ranking.snapshot() if ranking and ranking.others() > 0 else []
		GameState.journal.history.add(TrialHistory.entry(kind, level, won, _score, stake, group, rows))
	var more := w.trials.frenzy.more(self)
	venue.finish(more)
	if boss:
		ended.emit(won)
	elif more:
		w.trials.frenzy.follow(self)
	queue_free()


## Étage reconstruit pendant l'épreuve (console, sauvegarde changée) : l'ascenseur revient sous tension.
func _exit_tree() -> void:
	exiting = true
	w.music.trial = ""
	venue.set_on(false)
	if phase == Phase.DONE:
		return
	if is_instance_valid(w.board):
		w.board.set_lost(false)
	venue.collectors(true)
	if phase == Phase.PLAY:
		stop()
	w.elevator.hold(false)
	w.elevator.set_powered(true, false)
