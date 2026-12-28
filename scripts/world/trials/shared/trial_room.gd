class_name TrialRoom
extends RefCounted
## La salle pendant une épreuve (RoomTrial.venue) : noirs de bascule (blackout, undo_at_end : plafond au plus bas,
## RoomTrial.GLOOM, on devine les murs ; grand écran et ses LED, terminal et gyrophares éteints, seul le panneau EXIT
## luit ; le décor change au milieu, sans qu'on le voie), pépites en poussière (dust), collecteurs coupés.

const PUFFS := 40  ## nuages de poussière au plus, quand les pépites du sol disparaissent

var trial: RoomTrial
var on := false  ## noir en cours
var _terminal_on := true  ## terminal allumé avant le noir : rendu tel quel


func _init(t: RoomTrial) -> void:
	trial = t


## Noir pendant dark s ; swap au milieu ; back : lumière rendue ensuite (RoomTrial.relight), sinon c'est la fin de
## l'épreuve qui rallume.
func blackout(swap: Callable, dark := 0.6, back := true) -> void:
	set_on(true)
	var tw := trial.create_tween()
	tw.tween_interval(dark / 2.0)
	tw.tween_callback(swap)
	if back:
		tw.tween_interval(dark / 2.0)
		tw.tween_callback(trial.relight)
		tw.tween_callback(set_on.bind(false))


## Noir (v) : lumières de la salle au plus bas, grand écran et ses LED, terminal, gyrophares éteints ; sinon rendus (le
## plafond, lui, revient par RoomTrial.relight ou à la fin).
func set_on(v: bool) -> void:
	if v == on:
		return
	on = v
	var w := trial.w
	if v:
		trial.lights.power(false)
		trial.lights.dim(RoomTrial.GLOOM)
	if is_instance_valid(w.extractor):
		w.extractor.alarm(not v)
	if is_instance_valid(w.board):
		w.board.screen.visible = not v
		w.board.leds(not v and trial._led.a > 0.0, trial._led)
	var t := w.terminal
	if is_instance_valid(t):
		if v:
			_terminal_on = t.power.on
		t.power.on = _terminal_on and not v
		t.power.show()


## Décor de l'épreuve défait dans le noir, juste avant la fin de l'écran de résultat (la salle se rallume ensuite, ou le
## classement s'affiche).
func undo_at_end(swap: Callable, dark := 0.6) -> void:
	if not trial.is_inside_tree() or trial.phase == RoomTrial.Phase.DONE:
		return
	var tw := trial.create_tween()
	tw.tween_interval(maxf(RoomTrial.OUTRO - dark, 0.0))
	tw.tween_callback(blackout.bind(swap, dark, false))


## Pépites du sol en poussière ; held : celles que le joueur tient aussi.
func dust(held: bool) -> void:
	var w := trial.w
	var puffs := 0
	for f in w.pool:
		if f.active and (held or not f in w.player.held):
			if puffs < PUFFS:
				w.dust(f.global_position, Economy.color(f.mat))
				puffs += 1
			f.deactivate()


## Collecteurs de vente et de stockage coupés ou rendus ; pendant un boss, le stockage reste hors service.
func collectors(on: bool) -> void:
	var w := trial.w
	if is_instance_valid(w.collector):
		w.collector.set_powered(on)
	if is_instance_valid(w.storage) and not (on and trial.boss):
		w.storage.set_powered(on)
