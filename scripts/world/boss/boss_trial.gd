class_name BossTrial
extends Node
## Boss d'un étage (-10, puis -5 et -1), tant qu'il n'est pas battu, en temps limité (balance.json : bosses). La salle
## attend éteinte (sauf EXIT) ; quand le joueur sort de l'ascenseur, elle se rallume par à-coups comme en nouvelle
## partie (RoomLights.ignite), en rouge, puis le boss se déclenche ; l'ascenseur reste hors tension jusqu'à la fin. Alerte : le grand écran
## clignote rouge et blanc (« BOSS », puis « TEMPS LIMITÉ »), les LED de derrière font un chenillard rouge et orange,
## les bandeaux du plafond et le balisage alternent rouge et orange puis restent orange. Le décompte part ; une seconde
## après, un bloc géant tombe de l'extracteur (BossBlock). Deux déroulés. Sans frénésie : quatre faces à débarrasser de leurs pépites rouges
## (BossNubs) : devant (face à l'ascenseur), un côté au choix, derrière (face au grand écran), puis l'autre côté, autant
## de tours que le boss en demande (rounds : les pépites reviennent à chaque tour, le côté se choisit de nouveau). Entre
## deux, le bloc remonte dans l'extracteur et une épreuve de salle se joue (BossFrenzy), décompte en pause et caché.
## Avec frénésie (balance.json : frenzy) : les quatre faces à la suite, puis le bloc tourbillonne et projette des blocs
## rouges dans la salle (BossScatter), puis les épreuves s'enchaînent ; rounds tours, et les faces une dernière fois.
## Une épreuve ratée coûte des secondes (penalty). Le décompte revient, malus affiché, et le bloc retombe une seconde
## après. La dernière pépite cassée, le bloc explose : « FÉLICITATIONS »
## en vert et blanc, puis « BOSS VAINCU » ; l'étage du dessus est débloqué (pas d'argent). Décompte écoulé : le bloc remonte, « je ne veux plus vous voir ici », et l'étage se reverrouille
## (GameState.kick) : on y remonte en payant, moins cher à chaque échec (balance.json : boss_retry). Le joueur peut fuir
## à tout moment (BossFlee) : même défaite.
## Pendant le combat, le stockage personnel est hors service. Phase 2 : une pépite rouge à la fois (single), des
## pépites dorées qui rendent du temps (gold, gold_time), et au -1 le bloc tourbillonne et arrache tout au joueur
## avant d'exploser (BossVortex) ; ailleurs, au -1, il lâche des pépites en explosant (loot).

const RED := Color(1.0, 0.12, 0.08)
const ORANGE := Color(1.0, 0.48, 0.06)
const GREEN := Color(0.25, 1.0, 0.4)
const WHITE := Color(1.0, 1.0, 1.0)
const CUE := Color(1.0, 0.45, 0.35)  # repère de la face à attaquer
const SCREEN_RED := Color(0.66, 0.04, 0.03)
const SCREEN_GREEN := Color(0.05, 0.55, 0.16)
const BLINK := 0.25  # alternance des couleurs de l'écran (s)
const CHASE := 0.3  # chenillard des LED, alternance des lumières (s)
const TITLE := 2.4  # durée de « BOSS », puis de « TEMPS LIMITÉ » (s)
const DROP := 1.0  # du début du décompte à la chute du bloc (s)
const BACK := 1.0  # du retour du décompte, après une épreuve, à la réapparition du bloc (s)
const DRAIN := 0.6  # le malus s'écoule du décompte affiché (s)
const CHEER := 3.6  # durée de « FÉLICITATIONS » (s)
const KICK := 4.0  # « je ne veux plus vous voir ici » qui clignote, avant que l'ascenseur ne revienne (s)
const FLASH := 5  # dernières secondes du décompte : elles clignotent et bipent
const BONUS := 1.6  # « +N s » d'une pépite dorée, sous le décompte (s)
const SPOTS := 0.5  # projecteurs de la grille (GridSpots) en rouge faible pendant le combat, hors épreuves

enum Phase { WAIT, LIGHT, TITLE, FIGHT, TRIAL, RETURN, VORTEX, CHEER, FAIL, DONE, SCATTER }

var w: MineFloor
var floor_num := 0
var spec := {}  # réglages du boss (Economy.boss)
var phase := Phase.WAIT
var t := 0.0  # temps écoulé dans la phase (s)
var left := 0.0  # décompte (s), en pause pendant les épreuves
var stage := 0  # étapes finies (BossNubs.stage)
var penalty := 0.0  # malus des dernières épreuves, affiché au retour du décompte (s)
var fails := 0  # ... et leur nombre
var block: BossBlock
var frenzy: BossFrenzy
var flee: BossFlee  # le bouton rouge de l'ascenseur
var scatter: BossScatter
var display: BossDisplay
var lights: RoomLights  # bandeaux du plafond et balisage au sol
var _tick := -1  # dernier pas de chenillard appliqué
var _second := -1
var _bonus := 0.0  # « +N s » encore affiché (s)
var _skipping := false  # console : battu dès la fin de l'épreuve en cours
var _span := 0.0  # durée du combat, épreuves comprises (s), et épreuves ratées en tout : logs d'analyse
var _flops := 0


func _init(world: MineFloor) -> void:
	w = world
	floor_num = world.level_floor
	spec = Economy.boss(floor_num)
	display = BossDisplay.new(self)
	flee = BossFlee.new(self)
	frenzy = BossFrenzy.new(self)
	frenzy.done.connect(_on_trials)
	add_child(frenzy)


## Les quatre faces à la suite, des blocs dans la salle et une frénésie (balance.json : frenzy).
func quad() -> bool:
	return int(spec.frenzy) > 0


## Étapes d'un combat (une par mise en jeu de faces) : les tours et les faces une dernière fois avec frénésie, sinon
## quatre faces par tour.
static func stages_of(boss: Dictionary) -> int:
	return int(boss.rounds) + 1 if int(boss.frenzy) > 0 else 4 * int(boss.rounds)


## Salle éteinte, grand écran et collecteur coupés, jusqu'à l'entrée du joueur.
func _ready() -> void:
	lights = RoomLights.new(w)
	lights.power(false)
	w.board.screen.visible = false
	w.collector.set_powered(false)
	if is_instance_valid(w.storage):
		w.storage.set_powered(false)


## Grand écran d'un étage de boss sans combat : battu, « BOSS VAINCU » en vert ; renvoyé (GameState.kicked), la
## prière de partir, en rouge.
static func idle(world: MineFloor) -> void:
	if GameState.boss_beaten(world.level_floor):
		world.board.show_alert(world.tr("BOSS_BEATEN"), SCREEN_GREEN, WHITE)
		world.board.leds(true, GREEN)
	else:
		world.board.show_alert(world.tr("BOSS_KICKED"), SCREEN_RED, WHITE, world.tr("BOSS_COME_BACK"))
		world.board.leds(true, RED)


func _process(delta: float) -> void:
	if phase == Phase.WAIT:
		if _player_out():
			_next(Phase.LIGHT)
			w.elevator.set_powered(false)
			lights.ignite(self, _start, RED)
		return
	if phase in [Phase.FIGHT, Phase.SCATTER, Phase.TRIAL, Phase.RETURN]:
		_span += delta
	if phase == Phase.DONE or phase == Phase.TRIAL or phase == Phase.LIGHT or phase == Phase.VORTEX:
		return
	t += delta
	var step := floori(t / CHASE)
	var odd := floori(t / BLINK) % 2 == 1
	var chase := step != _tick
	_tick = step
	match phase:
		Phase.TITLE:
			display.screen(tr("BOSS") if t < TITLE else tr("LIMITED_TIME"), SCREEN_RED, WHITE, odd)
			if chase:
				lights.paint(RED if step % 2 == 0 else ORANGE)
			if t >= TITLE * 2:
				_next(Phase.FIGHT)
				left = float(spec.time)
				GameState.journal.find("boss")
				_log({"do": "start"})
				lights.paint(ORANGE)  # et le reste tant que le boss n'est pas battu
				lights.grid(RED, SPOTS)  # le bloc, seul éclairé de rouge
		Phase.FIGHT, Phase.SCATTER, Phase.RETURN:
			_count(delta, odd)
		Phase.CHEER:
			display.screen(tr("CONGRATULATIONS"), SCREEN_GREEN, WHITE, odd)
			if chase:
				lights.paint(GREEN if step % 2 == 0 else WHITE)
			if t >= CHEER:
				_finish()
		Phase.FAIL:
			display.screen(tr("BOSS_KICKED"), SCREEN_RED, WHITE, odd, tr("BOSS_COME_BACK"))
			if chase:
				lights.paint(RED if step % 2 == 0 else ORANGE)
			if t >= KICK:
				_kicked()
	if chase and phase != Phase.DONE:
		var green := phase == Phase.CHEER
		w.board.led_pattern(GREEN if green else RED, WHITE if green else ORANGE, step % 2 == 1)


## Décompte, pendant le combat et au retour d'une épreuve (le malus s'en écoule ; arrêté tant qu'aucun bloc de la salle
## n'est rouge) : le bloc
## tombe DROP s après le début, réapparaît BACK s après le retour d'une épreuve. Écoulé, le boss chasse le joueur.
func _count(delta: float, odd: bool) -> void:
	if phase != Phase.SCATTER or scatter.hot:
		left = maxf(left - delta, 0.0)
	_bonus -= delta
	var drain := penalty * maxf(1.0 - t / DRAIN, 0.0) if phase == Phase.RETURN else 0.0
	var shown := ceili(left + drain)
	display.screen(str(shown), SCREEN_RED, WHITE, odd and shown <= FLASH, display.caption(_bonus > 0.0))
	if shown != _second:
		_second = shown
		BoardAlert.pulse(w.board)
		if shown <= FLASH and shown > 0 and drain == 0.0:
			w.sfx.ui("beep", -10.0)
	if left <= 0.0 and (phase != Phase.RETURN or t >= BACK):
		lose()
	elif phase == Phase.FIGHT and block == null and t >= DROP:
		_drop()
	elif phase == Phase.RETURN and t >= BACK:
		_resume()


func _drop() -> void:
	block = BossBlock.make(w.level, w, floor_num)
	if stage > 0:
		block.nubs.show_face(stage)
	block.nubs.golden.connect(_on_golden)
	block.landed.connect(func(): block.nubs.stage(stage))
	block.nubs.cleared.connect(_on_cleared)
	block.drop()
	display.cue()


## Faces en jeu débarrassées de leurs pépites rouges : les dernières, le bloc explose ; sinon une épreuve, ou avec
## frénésie les blocs rouges dans la salle d'abord.
func _on_cleared() -> void:
	if phase != Phase.FIGHT:
		return
	if stage >= stages_of(spec) - 1:
		_win()
		return
	w.sfx.ui("step", -12.0)
	w.hud.cue.point(Callable())  # ce qui vient a peut-être son propre repère
	if quad():
		_next(Phase.SCATTER)
		scatter = BossScatter.run(self)
		scatter.cleared.connect(_trials)
	else:
		_trials()


## Le bloc remonte dans l'extracteur, les épreuves commencent, décompte en pause.
func _trials() -> void:
	w.hud.cue.point(Callable())
	block.retreat()
	_next(Phase.TRIAL)
	var n := maxi(int(spec.frenzy), 1)
	var slots := (int(spec.rounds) - stage) * n if quad() else stages_of(spec) - 1 - stage
	if n > 1:
		GameState.journal.find(TrialFrenzy.FOUND)  # celle d'une salle devient possible ; sa fiche est aux Archives
	frenzy.run(n, slots)


## Dernière pépite cassée (ou console) : le bloc explose, félicitations.
func _win() -> void:
	flee.arm(false)
	_log({"do": "end", "res": "won"})
	var j := GameState.journal
	j.record("boss", "", left / maxf(1.0, float(spec.time)))  # part du temps restant
	if left >= float(spec.time) * float(Missions.cfg().boss_fast):  # exploits « Expéditif », « Sans filet »
		j.record("boss_fast")
	if _flops == 0:
		j.record("boss_clean")
	if BossVortex.due(floor_num) and is_instance_valid(block):  # fin de la phase 2 : le tourbillon, puis won
		_next(Phase.VORTEX)
		w.hud.cue.point(Callable())
		BossVortex.run(self)
		return
	won(true)


## Le bloc explose (loot : il lâche ses pépites), « FÉLICITATIONS ».
func won(loot: bool) -> void:
	if is_instance_valid(block):
		block.explode()
		if loot:
			block.loot(int(spec.loot), floor_num)
	_next(Phase.CHEER)
	lights.grid(null)
	w.sfx.ui("boss_won")


## Console : battu sur-le-champ ; pendant une épreuve, celle-ci est d'abord gagnée (la fin de son déroulé) ; false
## s'il n'y a pas de combat en cours.
func skip() -> bool:
	match phase:
		Phase.TITLE, Phase.FIGHT, Phase.RETURN:
			_win()
		Phase.SCATTER:
			scatter.clear()
			_win()
		Phase.TRIAL:
			_skipping = true
			frenzy.halt()
			w.trials.skip()
		_:
			return false
	return true


## Pépite dorée cassée : du temps en plus, affiché un instant sous le décompte.
func _on_golden() -> void:
	if not phase in [Phase.FIGHT, Phase.SCATTER, Phase.RETURN]:
		return
	left += float(spec.gold_time)
	_bonus = BONUS
	w.sfx.ui("upgrade", -10.0)


## Fin des épreuves : chaque ratée coûte des secondes ; le décompte revient, et le bloc avec lui BACK s après.
func _on_trials(failed: int) -> void:
	_flops += failed
	if _skipping:
		_win()
		return
	if flee.fled:
		repaint()
		lose()
		return
	fails = failed
	penalty = float(spec.penalty) * failed
	left = maxf(left - penalty, 0.0)
	display.repaint()
	_second = -1
	_next(Phase.RETURN)
	if penalty > 0.0:
		w.sfx.ui("full")


## Le bloc retombe (le joueur qui se trouve dessous en est chassé) ; posé, sa face suivante passe en jeu.
func _resume() -> void:
	stage += 1
	block.nubs.show_face(stage)
	block.drop()
	_next(Phase.FIGHT)
	display.cue()


## Décompte écoulé, ou joueur qui fuit (BossFlee) : le bloc remonte dans l'extracteur, s'il n'y est pas déjà, et le boss
## chasse le joueur.
func lose() -> void:
	flee.arm(false)
	_log({"do": "end", "res": "fled" if flee.fled else "time"})
	_next(Phase.FAIL)
	lights.grid(null)
	w.hud.cue.point(Callable())
	if is_instance_valid(scatter):
		scatter.clear()
	if is_instance_valid(block):
		if block.rig.visible:
			block.retreat(true)
		else:
			block.queue_free()
	w.sfx.ui("boss_lost", -8.0)


## Début ou issue du combat, pour les logs d'analyse (Telemetry) ; « try » : combien de fois ce boss a été tenté.
func _log(d: Dictionary) -> void:
	d.merge({"f": floor_num, "try": int(GameState.boss_fails.get(str(floor_num), 0)) + 1, "s": snappedf(_span, 0.1),
		"left": snappedf(left, 0.1), "flops": _flops})
	Telemetry.note("boss", d)


## Le joueur est sorti de la cabine, à cet étage, ascenseur à l'arrêt.
func _player_out() -> bool:
	return Arrival.player_out(w, floor_num)


func _start() -> void:
	phase = Phase.TITLE
	t = 0.0
	w.elevator.set_powered(false)
	w.board.screen.visible = true
	w.collector.set_powered(true)
	w.music.boss = true  # un morceau de boss, au hasard, pendant le combat
	flee.arm(true)


func _next(p: Phase) -> void:
	phase = p
	t = 0.0
	_tick = -1


## Le prochain écran se repeint : une épreuve est passée dessus.
func repaint() -> void:
	display.repaint()
	w.board.leds(true, RED)


## Salle rendue à la normale, ascenseur sous tension.
func _end() -> void:
	phase = Phase.DONE
	w.hud.cue.point(Callable())
	w.music.boss = false
	lights.paint(null)
	lights.grid(null)
	w.board.leds(false)
	w.elevator.set_powered(true)
	w.storage.set_powered(true)
	queue_free()


func _finish() -> void:
	GameState.beat_boss(floor_num)
	_end()
	idle(w)
	InfoTips.boss_won(w)


## Chassé : l'écran le prie de partir (idle) ; l'étage se reverrouille dès qu'il l'aura quitté.
func _kicked() -> void:
	GameState.kick(floor_num)
	_end()
	idle(w)
	InfoTips.boss_lost(w)
	if flee.fled:
		w.elevator.press("call")  # il voulait partir : les portes s'ouvrent


## Étage reconstruit pendant le boss (console, sauvegarde changée) : l'ascenseur revient sous tension.
func _exit_tree() -> void:
	w.music.boss = false
	flee.arm(false)
	if phase != Phase.WAIT and phase != Phase.DONE:
		w.elevator.set_powered(true, false)
