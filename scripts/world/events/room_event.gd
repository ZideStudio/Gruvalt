class_name RoomEvent
extends Node3D
## Déroulé commun d'un événement de salle (Events) : d'abord la grille s'effondre bloc après bloc (PREP), puis alarme, lumières de la salle presque éteintes (plafond à dim de
## son intensité), gyrophares de l'extracteur allumés, ascenseur hors tension ; « ÉVÉNEMENT » et le nom de l'épreuve
## clignotent en grand sur le grand écran, puis ses règles (RULES) tant qu'elle n'a jamais été réussie, puis l'épreuve (sous-classes : begin, play, stop, qui appellent end) sur sa
## musique (Music.event), puis « RÉUSSI » ou « ÉCHEC » et leur jingle ; la musique habituelle reprend 5 s après. Gagné : reward_share du prix du prochain étage
## à débloquer, arrondi à un compte rond ; perdu : il ne reste que lose_keep de l'argent. L'accueil du grand écran anime
## le gain ou la perte, comme la récompense d'un boss. Les LED de derrière l'écran prennent toujours la couleur de son
## fond. Nœud de l'étage, en coordonnées de l'étage : il disparaît avec lui. Pendant un boss (boss), ni gain ni perte :
## il dit seulement s'il est réussi (ended), et le boss garde l'ascenseur hors tension. Les deux collecteurs (vente et
## stockage) sont coupés le temps de l'événement : ils n'avalent pas les pépites de l'épreuve. Chaque épreuve part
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
const INTRO := 3.5  # « ÉVÉNEMENT » et le nom de l'épreuve (s)
const RULES := 6.0  # ses règles, tant qu'elle n'a jamais été réussie (s)
const OUTRO := 3.0  # « RÉUSSI » ou « ÉCHEC » (s)
const HUSH := 5.0  # silence après le jingle de fin, avant que la musique habituelle ne reprenne (s)
const TITLES := {"fill": "EVENT_NAME_FILL", "colors": "EVENT_NAME_COLORS", "moves": "EVENT_NAME_MOVES",
	"pressure": "EVENT_NAME_PRESSURE", "targets": "EVENT_NAME_TARGETS", "dino": "EVENT_NAME_DINO",
	"rain": "EVENT_NAME_RAIN", "freeze": "EVENT_NAME_FREEZE", "anomaly": "EVENT_NAME_ANOMALY", "echo": "EVENT_NAME_ECHO", "lasers": "EVENT_NAME_LASERS", "flight": "EVENT_NAME_FLIGHT", "gas": "EVENT_NAME_GAS", "stealth": "EVENT_NAME_STEALTH", "flood": "EVENT_NAME_FLOOD"}
const GLOOM := 0.03  # plafond pendant un noir : on devine à peine les murs (le panneau EXIT reste allumé)
const PUFFS := 40  # nuages de poussière au plus, quand les pépites du sol disparaissent (wipe)

enum Phase { PREP, INTRO, RULES, PLAY, OUTRO, DONE }

signal ended(won: bool)  ## résultat affiché, salle rendue (boss)

var w: MineFloor
var kind := ""  # clé de l'événement dans balance.json (events)
var level := 1  # difficulté, de 1 à 3
var phase := Phase.PREP
var t := 0.0  # temps écoulé dans la phase (s)
var won := false
var boss := false  # entre deux faces d'un boss (Events.for_boss)
var dim := 0.1  # intensité du plafond pendant l'événement : on y voit un peu
var exiting := false  # l'étage disparaît (console, sauvegarde changée) : stop() sans animation de fin
var quiet_win := false  # réussie, sans le jingle : l'épreuve joue sa propre musique de succès (Écho)
var lights: RoomLights
var _shown := ""  # dernier état de l'écran appliqué
var _led := Color(0, 0, 0, 0)  # couleur actuelle des LED de derrière l'écran
var _dark := false  # noir en cours (blackout)
var _terminal_on := true  # terminal allumé avant le noir : rendu tel quel


func _init(world: MineFloor, lvl: int) -> void:
	w = world
	level = lvl


func _ready() -> void:
	lights = RoomLights.new(w)
	if is_instance_valid(w.terminal) and w.terminal.view:
		w.terminal.view.leave()  # devant le terminal : la vue revient au joueur, qui voit l'épreuve venir
	var crumbling := w.blocks.crumble()  # avant l'alerte : la grille s'effondre d'abord (PREP)
	_dust(false)  # et les pépites du sol avec elle, même celles qui volent encore
	if crumbling == 0:
		_alert()


## Alerte : salle éteinte, gyrophares, ascenseur et collecteurs coupés, alarme ; « ÉVÉNEMENT » sur le grand écran.
func _alert() -> void:
	_next(Phase.INTRO)
	w.music.stop_epic()  # la version électro d'un Écho réussi s'efface en fondu
	lights.power(false)
	if dim > 0.0:
		lights.dim(dim)
	w.extractor.alarm(true)
	w.elevator.set_powered(false)
	_collectors(false)
	w.sfx.ui("alarm", -4.0)


## Réglage de l'événement à sa difficulté (balance.json : events.<kind>.<key>).
func value(key: String) -> float:
	return Economy.event_value(kind, key, level)


## Les pépites du sol et celles du joueur (mains, seau, inventaire) partent en poussière : l'épreuve part de rien
## (les pépites viennent de la dalle qu'elle largue).
func wipe() -> void:
	_dust(true)
	w.player.held.clear()
	GameState.inventory = {}
	GameState.bucket = {}
	GameState.items_changed.emit()


## Salle nette, au départ de chaque épreuve : la grille s'est effondrée avant l'alerte (PREP ; ici, ce qui serait
## revenu depuis), les pépites du sol partent en poussière, le joueur garde les siennes. La grille revient pleine au
## largage retenu, après l'épreuve.
func sweep() -> void:
	w.blocks.crumble()
	_dust(false)


## Pépites en poussière ; held : celles que le joueur tient aussi.
func _dust(held: bool) -> void:
	var puffs := 0
	for f in w.pool:
		if f.active and (held or not f in w.player.held):
			if puffs < PUFFS:
				w.dust(f.global_position, Economy.color(f.mat))
				puffs += 1
			f.deactivate()


## Noir pendant dark (s) : plafond presque éteint (GLOOM), écrans et gyrophares coupés, seul le panneau EXIT luit ;
## swap est appelé au milieu, le décor change sans qu'on le voie ; back : lumière rendue ensuite (relight), sinon
## c'est _finish qui rallume.
func blackout(swap: Callable, dark := 0.6, back := true) -> void:
	_black(true)
	var tw := create_tween()
	tw.tween_interval(dark / 2.0)
	tw.tween_callback(swap)
	if back:
		tw.tween_interval(dark / 2.0)
		tw.tween_callback(relight)
		tw.tween_callback(_black.bind(false))


## Noir (on) : lumières de la salle au plus bas, grand écran et ses LED, terminal, gyrophares éteints ; sinon rendus
## (le plafond, lui, revient par relight ou _finish).
func _black(on: bool) -> void:
	if on == _dark:
		return
	_dark = on
	if on:
		lights.power(false)
		lights.dim(GLOOM)
	if is_instance_valid(w.extractor):
		w.extractor.alarm(not on)
	if is_instance_valid(w.board):
		w.board.screen.visible = not on
		w.board.leds(not on and _led.a > 0.0, _led)
	var t := w.terminal
	if is_instance_valid(t):
		if on:
			_terminal_on = t.power.on
		t.power.on = _terminal_on and not on
		t.power.show()


## Décor de l'épreuve défait dans le noir, juste avant que la salle ne se rallume à la fin de l'écran de résultat.
func undo_at_end(swap: Callable, dark := 0.6) -> void:
	if not is_inside_tree() or phase == Phase.DONE:
		return
	var tw := create_tween()
	tw.tween_interval(maxf(OUTRO - dark, 0.0))
	tw.tween_callback(blackout.bind(swap, dark, false))


## Lumières de l'épreuve, après un noir : le plafond à dim.
func relight() -> void:
	if dim > 0.0:
		lights.dim(dim)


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
	GameState.journal.find("event:" + kind)
	if win:
		GameState.journal.found["won:" + kind] = true  # réussie une fois : ses règles ne s'affichent plus
	if win and not boss:
		GameState.journal.record("event", kind)
	stop()
	w.blocks.crumble()  # ce qui reste d'une dalle de l'épreuve
	_next(Phase.OUTRO)
	w.music.event = ""
	w.music.hush(HUSH)
	if not (win and quiet_win):
		w.sfx.ui("event_won" if win else "event_lost", -2.0)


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
			screen(tr("EVENT_TITLE") + "\n" + tr(TITLES[kind]), SCREEN_ORANGE, WHITE, odd)
			if t >= INTRO:
				if GameState.journal.found.has("won:" + kind):
					_play()
				else:
					_next(Phase.RULES)
		Phase.RULES:
			screen(tr(TITLES[kind]), SCREEN_BLUE, WHITE, false, tr("EVENT_RULES_" + kind.to_upper()), [], true)
			if t >= RULES:
				_play()
		Phase.PLAY:
			play(delta)
		Phase.OUTRO:
			screen(tr("EVENT_WON") if won else tr("EVENT_LOST"), SCREEN_GREEN if won else SCREEN_RED, WHITE, odd)
			if t >= OUTRO:
				_finish()


## L'épreuve commence : sa musique, la salle nette, puis la sous-classe.
func _play() -> void:
	_next(Phase.PLAY)
	w.music.event = kind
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


## Collecteurs de vente et de stockage coupés ou rendus ; pendant un boss, le stockage reste hors service.
func _collectors(on: bool) -> void:
	if is_instance_valid(w.collector):
		w.collector.set_powered(on)
	if is_instance_valid(w.storage) and not (on and boss):
		w.storage.set_powered(on)


## Gain ou perte, salle rendue à la normale, puis le largage retenu.
func _finish() -> void:
	phase = Phase.DONE
	if _dark:
		_black(false)
	_collectors(true)
	if boss:
		lights.power(true)
		w.extractor.alarm(false)
		w.elevator.hold(false)
		ended.emit(won)
		queue_free()
		return
	var before := GameState.money
	var next := Economy.elevator_price(GameState.max_floor)  # prix du prochain étage à débloquer
	if won:
		GameState.money += Economy.round_down(next * float(Economy.data.events.reward_share))
	else:
		GameState.money = before * float(Economy.data.events.lose_keep)
	GameState.save_game()
	w.board.leds(false)
	w.board.show_status(GameState.money - before, before, "EVENT_REWARD" if won else "EVENT_PENALTY")
	lights.power(true)
	w.extractor.alarm(false)
	w.elevator.hold(false)
	w.elevator.set_powered(true)
	w.blocks.resume()
	queue_free()


## Étage reconstruit pendant l'événement (console, sauvegarde changée) : l'ascenseur revient sous tension.
func _exit_tree() -> void:
	exiting = true
	w.music.event = ""
	if _dark:
		_black(false)
	if phase == Phase.DONE:
		return
	_collectors(true)
	if phase == Phase.PLAY:
		stop()
	w.elevator.hold(false)
	w.elevator.set_powered(true, false)
