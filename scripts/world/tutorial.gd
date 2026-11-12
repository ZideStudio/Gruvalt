class_name Tutorial
extends Node3D
## Nouvelle partie, à l'étage du départ (enfant de l'étage, comme BossEvent). La cabine attend fermée un étage plus
## bas, dans une coque du premier étage (tout y affiche -13), puis monte et s'ouvre ; le grand écran souhaite la
## bienvenue au prisonnier. Une fois le joueur sorti, le tutoriel avance par objectifs (STEPS), un à la fois, sur le
## grand écran seulement (BoardFeed, rien au HUD) : l'objectif et sa case sous la vidéo de l'étape, une caméra qui
## glisse vers ce qu'il faut faire puis bouge à peine, pour montrer que l'image vit encore. Atteint, la case se coche
## et les LED de derrière passent au vert, puis vient le suivant. L'étape en cours est sauvegardée (GameState.tutorial) et reprend au chargement.

const WAIT := 1.5  # cabine à l'arrêt avant la montée (s)
const RISE := 8.0  # durée de la montée (s)
const WELCOME := 2.5  # la bienvenue reste au moins ce temps après l'arrivée (s)
const MOVE := 5.0  # travelling de la caméra au début d'une étape (s)
const FADE := 0.4  # fondu au noir de la vidéo, en début et en fin d'étape (s)
const BYE := 6.0  # durée du mot de la fin, comptée face au grand écran (s)
const OUT_AT := 1.1  # objectif coché : la vidéo s'éteint à partir de là, avant l'étape suivante (s)
const FOV := 32.0  # vertical : l'écran est très large
const NOT_IN_FEED := 1 << 18  # calque 19 : invisible pour la caméra (les outils en main du joueur)
const BG := Color(0.035, 0.045, 0.065)
const GREEN := Color(0.2, 1.0, 0.35)  # LED de l'écran, objectif atteint
const WARN := 1.6  # durée du « Non, pas ici ! » (s)
const STEPS := ["TUTO_BREAK", "TUTO_PICK_UP", "TUTO_SELL", "TUTO_EARN", "TUTO_STORE", "TUTO_UNLOCK", "TUTO_ELEVATOR"]
## Étapes où l'on doit vendre : une pépite jetée au stockage y vaut un « Non, pas ici ! ».
const SELLING := ["TUTO_SELL", "TUTO_EARN"]
const UNLOCK := "grab"  # objet à débloquer au terminal : les gants
const ITEM := "GLOVES"  # son nom

enum Phase { RIDE, WELCOME, STEPS, DONE, BYE }

var w: MineFloor
var phase := Phase.RIDE
var t := 0.0  # temps écoulé dans la phase (s)
var _cellar: Node3D  # coque de l'étage du dessous, d'où part la cabine
var _vp: SubViewport
var _cam: Camera3D
var _caption := ""  # objectif en cours, tel qu'affiché
var _shot := []  # plan de l'étape : caméra au début, à la fin, point visé au début, à la fin (coordonnées de l'étage)
var _fired := {}  # faits survenus pendant l'étape (GameState.happened)
var _frame := 0
var _age := 0.0  # temps depuis le début de l'étape (s) : le travelling continue pendant la coche
var _tools := {}  # instances cachées à la caméra -> leurs calques d'origine : outils en main du joueur
var _spots := {}  # positions (étage) du terminal et du collecteur de stockage


func _init(world: MineFloor) -> void:
	w = world


func _ready() -> void:
	GameState.happened.connect(_on_happened)
	if not GameState.intro:  # partie chargée en plein tutoriel : il reprend à son étape
		_start_steps()
		return
	var below := Shaft.gap(w.level_floor)
	_cellar = w.build_shell(w.level_floor)
	_cellar.position.y -= below
	w.elevator.place(w.level.position.y - below, w.outer_doors)
	w.player.global_position.y -= below
	w.player.empty_hands()  # il prend lui-même sa pioche (touche 1)
	Settings.force("hud", false)  # HUD caché pendant la montée ; il revient avec le premier objectif
	w.elevator.lift(RISE, WAIT)
	w.board.show_alert(tr("WELCOME_PRISONER") % GameState.prisoner, BG, UiKit.TEXT)


func _next(p: Phase) -> void:
	phase = p
	t = 0.0


func _process(delta: float) -> void:
	t += delta
	_age += delta
	match phase:
		Phase.RIDE:
			if not w.elevator.riding:  # arrivée : la partie commence pour de bon
				_cellar.queue_free()
				GameState.intro = false
				GameState.save_game()
				_next(Phase.WELCOME)
		Phase.WELCOME:
			if t >= WELCOME and _player_out():
				_start_steps()
		Phase.STEPS:
			_film()
			if _done(STEPS[GameState.tutorial]):
				_next(Phase.DONE)
				_complete()
		Phase.DONE:
			_film()
		Phase.BYE:
			if not _facing_board(0.5):  # le mot de la fin ne s'écoule que sous les yeux du joueur
				t -= delta
			if t >= BYE:
				w.board.show_status()
				queue_free()


## Comme pour le boss : sorti de la cabine, sur l'étage, ascenseur à l'arrêt.
func _player_out() -> bool:
	var e := w.elevator
	return not e.riding and not e._player_near() and absf(w.player.global_position.y - w.level.global_position.y) < 3.0


func _start_steps() -> void:
	if Settings.forced.has("hud"):  # le HUD revient (sauf si H l'a déjà repris)
		Settings.set_value("hud", true)
	for c in w.level.get_children():  # enfants directs : pas les postes des salles voisines
		if c is Terminal or c is StorageCollector:
			_spots[c.get_script()] = c.position
	_vp = SubViewport.new()
	_vp.size = w.board.res
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_vp.positional_shadow_atlas_16_bits = false  # comme le rendu principal : les biais faibles des projecteurs l'exigent
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.cull_mask = 0xFFFFF & ~NOT_IN_FEED
	# Petite image : sans les effets les plus chers du rendu principal.
	var env: Environment = w.env.duplicate()
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	_cam.environment = env
	_vp.add_child(_cam)
	_cam.current = true
	_hide(w.player.cam, _tools)  # pas de pioche qui flotte dans le plan
	_begin()


## Étape en cours : objectif au HUD, sa vidéo sur le grand écran.
func _begin() -> void:
	if GameState.tutorial >= STEPS.size():
		_finish()
		return
	var key: String = STEPS[GameState.tutorial]
	_next(Phase.STEPS)
	_age = 0.0
	_fired.clear()
	_shot = _plan(key)
	var text := _text(key)
	_caption = text
	BoardFeed.show(w.board, _vp.get_texture(), text)
	BoardFeed.money(w.board, key == "TUTO_EARN")
	_film()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE  # première image du plan, même hors de vue


## Objectif atteint : coche et LED vertes, la vidéo s'éteint (OUT_AT), puis l'étape suivante.
func _complete() -> void:
	w.board.leds(true, GREEN)
	w.sfx.ui("step", -16.0)
	var tw := BoardFeed.tick(w.board)
	tw.tween_interval(OUT_AT + FADE - 0.35)
	tw.tween_callback(_advance)


func _advance() -> void:
	w.board.leds(false)
	GameState.tutorial += 1
	GameState.save_game()
	BoardFeed.money(w.board, false)
	_begin()


func _finish() -> void:
	_restore(_tools)
	if is_instance_valid(_vp):
		_vp.queue_free()
	var bye := tr("TUTO_END").split("\n", true, 1)  # première ligne en titre, la suite en sous-titre
	w.board.show_alert(bye[0], BG, UiKit.TEXT, bye[1] if bye.size() > 1 else "")
	BoardFeed.stop(w.board)
	_next(Phase.BYE)


## Ce que coûte l'objet à débloquer (UNLOCK, au niveau 0) : les étapes « gagnez » et « déposez » en reprennent les
## chiffres exacts, pour pouvoir l'acheter juste après.
func _cost() -> float:
	return Economy.upgrade_cost(UNLOCK, 0)


func _frags() -> Dictionary:
	return Economy.upgrade_fragments(UNLOCK, 0)


func _text(key: String) -> String:
	match key:
		"TUTO_EARN":
			return tr(key) % UiKit.money(_cost())
		"TUTO_STORE":
			var parts := PackedStringArray()
			for m in _frags():
				parts.append("%d {ore:%s}" % [_frags()[m], m])  # « {ore:m} » : l'icône de la pépite
			return tr(key) % " + ".join(parts)
		"TUTO_UNLOCK":
			return tr(key) % tr(ITEM).capitalize()
	return tr(key)


func _done(key: String) -> bool:
	match key:
		"TUTO_BREAK":
			return _fired.has("break")
		"TUTO_PICK_UP":
			return not w.player.held.is_empty()
		"TUTO_SELL":
			return _fired.has("sell")
		"TUTO_EARN":
			return GameState.money >= _cost()
		"TUTO_STORE":
			for m in _frags():
				if GameState.stored(m) < int(_frags()[m]):
					return false
			return true
		"TUTO_UNLOCK":
			return GameState.level(UNLOCK) > 0
	return w.elevator.is_open  # TUTO_ELEVATOR


func _on_happened(what: String) -> void:
	_fired[what] = true
	if what == "store" and phase == Phase.STEPS and STEPS[GameState.tutorial] in SELLING:
		w.board.show_alert(tr("TUTO_NOT_HERE"), BossEvent.SCREEN_RED, Color.WHITE)  # comme l'alerte du boss
		w.sfx.ui("error")
		BoardAlert.pulse(w.board)
		get_tree().create_timer(WARN, false).timeout.connect(_back_to_feed)


## Après l'avertissement : retour à la vidéo de l'étape (sauf si le tutoriel a avancé jusqu'à la fin entre-temps).
func _back_to_feed() -> void:
	if phase in [Phase.STEPS, Phase.DONE] and w.board.page == "alert" and is_instance_valid(_vp):
		BoardFeed.show(w.board, _vp.get_texture(), _caption)


## Vidéo de l'étape : fondus, travelling, puis léger flottement. Rendue à mi-cadence, et seulement quand le grand
## écran est devant le joueur : l'image garde sinon sa dernière vue.
func _film() -> void:
	var k := _age / MOVE
	var a := t / FADE if phase == Phase.STEPS else (OUT_AT + FADE - t) / FADE
	BoardFeed.dim(w.board, clampf(a, 0.0, 1.0))
	var e := smoothstep(0.0, 1.0, minf(k, 1.0))
	var time := Time.get_ticks_msec() / 1000.0
	var drift := Vector3(sin(time * 0.7), sin(time * 0.9) * 0.6, cos(time * 0.6)) * 0.05 * clampf(k - 0.8, 0.0, 1.0)
	var pos: Vector3 = _shot[0].lerp(_shot[1], e) + drift
	var look: Vector3 = _shot[2].lerp(_shot[3], e) + drift * 0.4
	_cam.global_transform = Transform3D(Basis(), w.level.to_global(pos)).looking_at(w.level.to_global(look), Vector3.UP)
	_frame += 1
	if _frame % 2 == 0 and _facing_board(0.2):
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## Le grand écran est devant le joueur : cosinus de l'angle entre la vue et l'écran au-dessus de `min_dot`.
func _facing_board(min_dot: float) -> bool:
	var cam := w.player.cam
	var to_board := (w.board.global_position - cam.global_position).normalized()
	return -cam.global_basis.z.dot(to_board) > min_dot


## Étage reconstruit en cours de route (console, sauvegarde changée) : rien ne doit rester derrière.
func _exit_tree() -> void:
	if is_instance_valid(_cellar):
		_cellar.queue_free()
	if is_instance_valid(w.board):
		BoardFeed.stop(w.board)
	_restore(_tools)
	Settings.forced.erase("hud")


## Cellule montrée : la plus proche de l'ascenseur qui porte un bloc.
func _pick_cell() -> int:
	var lift := Vector3(0, 0, -MineFloor.room_half(w.blocks.field.size))
	var best := 0
	var best_d := INF
	for i in w.blocks.views.size():
		var v = w.blocks.views[i]
		if v is Array and v.any(func(b): return is_instance_valid(b)):
			var d := w.blocks.cell_center(i).distance_squared_to(lift)
			if d < best_d:
				best = i
				best_d = d
	return best


## Plan de l'étape : caméra au début, à la fin, point visé au début, à la fin.
func _plan(key: String) -> Array:
	var r := MineFloor.room_half(w.blocks.field.size)
	var b := w.blocks.cell_center(_pick_cell())
	var col := w.collector.position  # adossé au mur gauche, gueule vers +x
	var term: Vector3 = _spots.get(Terminal, Vector3(r, 0, 0))  # contre le mur droit, écran vers -x
	var bin: Vector3 = _spots.get(StorageCollector, term)
	match key:
		"TUTO_BREAK":
			return [b + Vector3(-1.7, 1.5, -2.9), b + Vector3(-0.9, 1.1, -2.1), b + Vector3(0, 0.45, 0), b + Vector3(0, 0.5, 0)]
		"TUTO_PICK_UP":
			return [b + Vector3(1.4, 1.9, -2.6), b + Vector3(0.8, 1.4, -1.9), b + Vector3(0, 0.0, 0.1), b + Vector3(0, 0.05, 0)]
		"TUTO_SELL":
			return [col + Vector3(5.2, 2.4, -2.8), col + Vector3(3.6, 1.7, -1.7), col + Vector3(0.8, 0.95, 0), col + Vector3(0.8, 0.9, 0)]
		"TUTO_EARN":
			return [b.lerp(col, 0.5) + Vector3(1.5, 4.5, -6.0), b.lerp(col, 0.5) + Vector3(0.8, 3.2, -4.4), b.lerp(col, 0.4), b.lerp(col, 0.6)]
		"TUTO_STORE":
			var mouth := bin + Vector3(-StorageCollector.HEAD.z / 2, StorageCollector.MOUTH_Y, 0)  # bouche, face à la salle
			return [mouth + Vector3(-3.0, 0.9, -1.4), mouth + Vector3(-1.9, 0.45, -0.75), mouth + Vector3(0, 0.05, 0), mouth]
		"TUTO_UNLOCK":
			return [term + Vector3(-2.2, 1.8, 1.1), term + Vector3(-1.3, 1.5, 0.45), term + Vector3(0, 1.3, 0), term + Vector3(0, 1.3, 0)]
	return [Vector3(0, 1.75, -r + 8.5), Vector3(0, 1.6, -r + 4.2), Vector3(0, 1.4, -r - 1.0), Vector3(0, 1.35, -r - 1.5)]


## Cache node et ses descendants à la caméra ; d garde leurs calques d'origine.
func _hide(node: Node, d: Dictionary) -> void:
	for v in node.find_children("*", "VisualInstance3D", true, false):
		if not d.has(v):
			d[v] = v.layers
			v.layers = NOT_IN_FEED


func _restore(d: Dictionary) -> void:
	for v in d:
		if is_instance_valid(v):
			v.layers = d[v]
	d.clear()
