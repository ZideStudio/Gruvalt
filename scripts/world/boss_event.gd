class_name BossEvent
extends Node
## Boss d'un étage (le premier au -10), tant qu'il n'est pas battu. Il se déclenche quand le joueur sort de
## l'ascenseur, qui reste hors tension jusqu'à la fin. Alerte : le grand écran clignote rouge et blanc (« BOSS »,
## puis « TEMPS LIMITÉ »), les LED de derrière font un chenillard rouge et orange, les bandeaux du plafond et le
## balisage alternent rouge et orange puis restent orange. Décompte, puis « FÉLICITATIONS » en vert et blanc ;
## l'accueil revient et la récompense s'y anime. Le combat n'existe pas encore : à la fin du décompte, le boss est
## toujours battu.

const RED := Color(1.0, 0.12, 0.08)
const ORANGE := Color(1.0, 0.48, 0.06)
const GREEN := Color(0.25, 1.0, 0.4)
const WHITE := Color(1.0, 1.0, 1.0)
const SCREEN_RED := Color(0.66, 0.04, 0.03)
const SCREEN_GREEN := Color(0.05, 0.55, 0.16)
const BLINK := 0.25  # alternance des couleurs de l'écran (s)
const CHASE := 0.3  # chenillard des LED, alternance des lumières (s)
const TITLE := 2.4  # durée de « BOSS », puis de « TEMPS LIMITÉ » (s)
const CHEER := 3.6  # durée de « FÉLICITATIONS » (s)
const FLASH := 3  # dernières secondes du décompte, qui clignotent

enum Phase { WAIT, TITLE, COUNT, CHEER, DONE }

var w: MineFloor
var floor_num := 0
var phase := Phase.WAIT
var t := 0.0  # temps écoulé dans la phase (s)
var _tick := -1  # dernier pas de chenillard appliqué
var _shown := ""  # dernier état de l'écran appliqué (texte et couleurs)
var _second := -1
var _base := {}  # couleurs d'origine des lumières de w.rig


func _init(world: MineFloor) -> void:
	w = world
	floor_num = world.level_floor


func _process(delta: float) -> void:
	if phase == Phase.WAIT:
		if _player_out():
			_start()
		return
	if phase == Phase.DONE:
		return
	t += delta
	var step := floori(t / CHASE)
	var odd := floori(t / BLINK) % 2 == 1
	var chase := step != _tick
	_tick = step
	match phase:
		Phase.TITLE:
			_screen(tr("BOSS") if t < TITLE else tr("LIMITED_TIME"), SCREEN_RED, WHITE, odd)
			if chase:
				_lights(RED if step % 2 == 0 else ORANGE)
				w.board.led_pattern(RED, ORANGE, step % 2 == 1)
			if t >= TITLE * 2:
				_next(Phase.COUNT)
				_lights(ORANGE)  # et le reste tant que le boss n'est pas battu
		Phase.COUNT:
			var time := float(Economy.boss(floor_num).time)
			var left := maxi(ceili(time - t), 0)
			_screen(str(left), SCREEN_RED, WHITE, odd and left <= FLASH)
			if left != _second:
				_second = left
				BoardAlert.pulse(w.board)
			if chase:
				w.board.led_pattern(RED, ORANGE, step % 2 == 1)
			if t >= time:
				_next(Phase.CHEER)  # pas encore de combat : le boss est battu
		Phase.CHEER:
			_screen(tr("CONGRATULATIONS"), SCREEN_GREEN, WHITE, odd)
			if chase:
				_lights(GREEN if step % 2 == 0 else WHITE)
				w.board.led_pattern(GREEN, WHITE, step % 2 == 1)
			if t >= CHEER:
				_finish()


## Le joueur est sorti de la cabine, à cet étage, ascenseur à l'arrêt.
func _player_out() -> bool:
	var e := w.elevator
	return GameState.floor_num == floor_num and not e.riding and not e._player_near() \
		and absf(w.player.global_position.y - w.level.global_position.y) < 3.0


func _start() -> void:
	phase = Phase.TITLE
	t = 0.0
	w.elevator.set_powered(false)
	w.music.boss = true  # un morceau de boss, au hasard, pendant le décompte
	var rig := w.rig
	if rig.has("strip"):
		_base.strip = rig.strip.emission
		_base.strip_lights = rig.strip_lights.map(func(l): return l.light_color)
	for key in ["cross", "disc"]:
		if rig.has(key):
			_base[key] = rig[key].albedo_color
	if rig.has("halo"):
		_base.halo = rig.halo.albedo_color
	if rig.has("spots") and not rig.spots.is_empty():
		_base.spots = rig.spots[0].light_color


func _next(p: Phase) -> void:
	phase = p
	t = 0.0
	_tick = -1


## Écran d'alerte : fond bg et texte fg, inversés si swap. Rien n'est repeint tant que rien ne change.
func _screen(text: String, bg: Color, fg: Color, swap: bool) -> void:
	var key := text + str(swap) + bg.to_html()
	if key == _shown:
		return
	_shown = key
	w.board.show_alert(text, fg if swap else bg, bg if swap else fg)


## Bandeaux du plafond (et leurs lampes) et balisage au sol, d'une seule couleur ; null : leurs couleurs d'origine.
func _lights(c: Variant) -> void:
	var rig := w.rig
	if rig.has("strip"):
		var sc: Color = _base.strip if c == null else c
		rig.strip.albedo_color = sc
		rig.strip.emission = sc
		for k in rig.strip_lights.size():
			rig.strip_lights[k].light_color = _base.strip_lights[k] if c == null else c
	for key in ["cross", "disc"]:
		if rig.has(key):
			var mc: Color = _base[key] if c == null else c
			rig[key].albedo_color = mc
			rig[key].emission = mc
	if rig.has("halo"):
		rig.halo.albedo_color = _base.halo if c == null else c
	for s in rig.get("spots", []):
		s.light_color = _base.spots if c == null else c


func _finish() -> void:
	phase = Phase.DONE
	w.music.boss = false
	_lights(null)
	w.board.leds(false)
	var before := GameState.money
	GameState.beat_boss(floor_num)
	w.board.show_status(GameState.money - before, before)
	w.elevator.set_powered(true)
	queue_free()


## Étage reconstruit pendant l'alerte (console, sauvegarde changée) : l'ascenseur revient sous tension.
func _exit_tree() -> void:
	w.music.boss = false
	if phase != Phase.WAIT and phase != Phase.DONE:
		w.elevator.set_powered(true, false)
