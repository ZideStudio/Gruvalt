class_name TrialRoom
extends RefCounted
## La salle pendant une épreuve (RoomTrial.venue) : noirs de bascule (blackout, undo_at_end : plafond au plus bas,
## RoomTrial.GLOOM, on devine les murs ; grand écran et ses LED, terminal et gyrophares éteints, seul le panneau EXIT
## luit ; le décor change au milieu, sans qu'on le voie), pépites en poussière (dust ; salle nette : sweep, wipe),
## collecteurs coupés ; replacement du joueur dans le noir (place, départ tiré : spawn).

const PUFFS := 40  ## nuages de poussière au plus, quand les pépites du sol disparaissent
const PLACE := 1.0  ## noir d'un replacement (s), même en solo
const WALL := 2.5  ## départ tiré : marge aux murs et au mobilier qui les longe (m)
const LANDING := 4.0  ## ni devant la porte palière (m)
const NEAR := 3.0  ## plus près que ça du centre de la salle : face au grand écran (m)
const VIEW := 0.6  ## face au centre, le grand écran à moins de cet angle du regard (rad) : toujours en vue
const BODY := Vector3(0.9, 1.8, 0.9)  ## place libre pour s'y tenir

var trial: RoomTrial
var on := false  ## noir en cours
var _terminal_on := true  ## terminal allumé avant le noir : rendu tel quel


func _init(t: RoomTrial) -> void:
	trial = t


## Fin de l'épreuve : salle rendue (lumières, gyrophares, ascenseur, collecteurs) ; hors boss (qui garde l'ascenseur
## hors tension), gain ou perte versé et animé sur l'accueil du grand écran, puis le largage retenu.
func finish() -> void:
	var w := trial.w
	set_on(false)
	collectors(true)
	trial.lights.power(true)
	w.extractor.alarm(false)
	w.elevator.hold(false)
	if trial.boss:
		return
	var before := GameState.money
	GameState.money = maxf(before + trial.stake, 0.0)
	GameState.save_game()
	w.board.leds(false)
	var note := ""  # bonus de groupe, sous la récompense ou la pénalité
	if trial.group:
		var cut := float(Economy.data.trials.group_bonus if trial.won else Economy.data.trials.group_relief)
		note = w.board.tr("TRIAL_GROUP_BONUS" if trial.won else "TRIAL_GROUP_RELIEF") % roundi(cut * 100.0)
	w.board.show_status(GameState.money - before, before, "TRIAL_REWARD" if trial.won else "TRIAL_PENALTY", note)
	w.hud.ar.gain(GameState.money - before, "TRIAL_REWARD" if trial.won else "TRIAL_PENALTY", note)
	w.elevator.set_powered(true)
	w.blocks.resume()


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


## Les pépites du sol et celles du joueur (mains, seau, inventaire) partent en poussière : l'épreuve part de rien
## (les pépites viennent de la dalle qu'elle largue).
func wipe() -> void:
	dust(true)
	trial.w.player.held.clear()
	GameState.inventory = {}
	GameState.bucket = {}
	GameState.items()


## Salle nette, au départ de chaque épreuve : la grille s'est effondrée avant l'alerte (PREP ; ici, ce qui serait
## revenu depuis), les pépites du sol partent en poussière, le joueur garde les siennes. La grille revient pleine au
## largage retenu, après l'épreuve.
func sweep() -> void:
	trial.w.blocks.crumble()
	dust(false)


## Replacement (couleurs à chaque manche, plaque au départ) : noir de PLACE s, même en solo ; au milieu, le joueur posé
## en at (coordonnées de l'étage), immobile, face au centre de la salle, ou au grand écran s'il en est tout près ; la
## lumière revient (plafond de l'épreuve), puis done. Même durée partout : en épreuve commune, tous repartent ensemble,
## du même point, tournés du même côté.
func place(at: Vector3, done: Callable) -> void:
	set_on(true)
	var tw := trial.create_tween()
	tw.tween_interval(PLACE / 2.0)
	tw.tween_callback(_put.bind(at))
	tw.tween_interval(PLACE / 2.0)
	tw.tween_callback(func() -> void:
		if trial.phase != RoomTrial.Phase.PLAY:  # finie entre-temps (console)
			return
		trial.lights.dim(trial.dim)
		set_on(false)
		done.call())


## Départ tiré (couleurs) : le centre d'une case de 1 m, libre, loin des murs et de la porte palière, d'où le grand
## écran reste en vue une fois tourné vers le centre (jamais dans le dos). Places mélangées par la graine de l'épreuve,
## puis filtrées : le même départ pour tous en épreuve commune (salle et mobilier identiques).
func spawn() -> Vector3:
	var room := MineFloor.ROOM_HALF
	var m := floori(room - WALL)
	var spots := []
	for i in range(-m, m):
		for j in range(-m, m):
			spots.append(Vector3(i + 0.5, 0.0, j + 0.5))
	trial.share.mix(spots)
	var screen := _screen()
	for s: Vector3 in spots:
		if absf(s.x) < LANDING and s.z < -room + LANDING:
			continue
		var look := _aim(s) - s
		var to := screen - s
		if absf(Vector2(look.x, look.z).angle_to(Vector2(to.x, to.z))) <= VIEW and _free(s):
			return s
	return Vector3.ZERO


func _put(at: Vector3) -> void:
	if trial.phase != RoomTrial.Phase.PLAY:
		return
	var p := trial.w.player
	p.global_position = trial.to_global(at) + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	var d := trial.to_global(_aim(at)) - p.global_position
	p.rotation.y = atan2(-d.x, -d.z)
	p.cam.rotation.x = 0.0


## Où regarder depuis at : le centre de la salle, ou le grand écran tout près du centre.
func _aim(at: Vector3) -> Vector3:
	return Vector3.ZERO if Vector2(at.x, at.z).length() >= NEAR else _screen()


## Le grand écran (coordonnées de l'étage) : au fond, en face de la porte palière.
func _screen() -> Vector3:
	var b := trial.w.board
	return trial.to_local(b.global_position) if is_instance_valid(b) else Vector3(0.0, 0.0, MineFloor.ROOM_HALF)


func _free(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = BODY
	q.shape = box
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), trial.to_global(at + Vector3.UP * (BODY.y / 2.0 + 0.1)))
	return trial.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
