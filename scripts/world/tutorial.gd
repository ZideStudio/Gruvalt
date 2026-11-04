class_name Tutorial
extends Node3D
## Nouvelle partie, à l'étage du départ (enfant de l'étage, comme BossEvent). La cabine attend fermée un étage plus
## bas, dans une coque du premier étage (tout y affiche -13), puis monte et s'ouvre ; le grand écran souhaite la
## bienvenue au prisonnier. Une fois le joueur sorti, il passe en vue en jeu (BoardFeed) : plan par plan, une caméra
## montre le bloc à casser, ses pépites au sol, le collecteur, le terminal puis l'ascenseur ; « Amusez-vous bien », et
## l'accueil revient. Le joueur joue pendant ce temps s'il le veut. Le bloc cassé n'est qu'une mise en scène, pour la
## caméra seule (calques de rendu) : le bloc y disparaît et des pépites jonchent le sol autour.

const WAIT := 1.5  # cabine à l'arrêt avant la montée (s)
const RISE := 8.0  # durée de la montée (s)
const WELCOME := 2.5  # la bienvenue reste au moins ce temps après l'arrivée (s)
const SHOT := 6.0  # durée d'un plan, fondus compris : le temps de lire deux lignes (s)
const FADE := 0.4  # fondu au noir, en début et en fin de plan (s)
const BYE := 5.0  # durée de « Amusez-vous bien » (s)
const FOV := 32.0  # vertical : l'écran est très large
const NOT_IN_FEED := 1 << 18  # calque 19 : invisible pour la caméra (le bloc montré cassé, les outils du joueur)
const FEED_ONLY := 1 << 19  # calque 20 : visible pour elle seule (les pépites mises en scène)
const BG := Color(0.035, 0.045, 0.065)

enum Phase { RIDE, WELCOME, SHOTS, BYE }

var w: MineFloor
var phase := Phase.RIDE
var t := 0.0  # temps écoulé dans la phase (s)
var _cellar: Node3D  # coque de l'étage du dessous, d'où part la cabine
var _vp: SubViewport
var _cam: Camera3D
var _shots := []  # [sous-titre, caméra au début, à la fin, point visé au début, à la fin], coordonnées de l'étage
var _shot := -1
var _cell := 0  # cellule du bloc montré
var _tools := {}  # instances cachées à la caméra -> leurs calques d'origine : outils en main du joueur
var _staged := {}  # ... et le bloc montré cassé
var _props: Node3D  # pépites mises en scène


func _init(world: MineFloor) -> void:
	w = world


func _ready() -> void:
	var below := Shaft.gap(w.level_floor)
	_cellar = w.build_shell(w.level_floor)
	_cellar.position.y -= below
	w.elevator.place(w.level.position.y - below, w.outer_doors)
	w.player.global_position.y -= below
	w.player.empty_hands()  # il prend lui-même sa pioche (touche 1)
	Settings.force("hud", false)  # HUD caché pendant toute la cinématique ; H le rend au joueur, pour de bon
	w.elevator.lift(RISE, WAIT)
	w.board.show_alert(tr("WELCOME_PRISONER") % GameState.prisoner, BG, UiKit.TEXT)


func _next(p: Phase) -> void:
	phase = p
	t = 0.0


func _process(delta: float) -> void:
	t += delta
	match phase:
		Phase.RIDE:
			if not w.elevator.riding:  # arrivée : la partie commence pour de bon
				_cellar.queue_free()
				GameState.intro = false
				GameState.save_game()
				_next(Phase.WELCOME)
		Phase.WELCOME:
			if t >= WELCOME and _player_out():
				_start_shots()
		Phase.SHOTS:
			_film()
		Phase.BYE:
			if t >= BYE:
				w.board.show_status()
				queue_free()


## Comme pour le boss : sorti de la cabine, sur l'étage, ascenseur à l'arrêt.
func _player_out() -> bool:
	var e := w.elevator
	return not e.riding and not e._player_near() and absf(w.player.global_position.y - w.level.global_position.y) < 3.0


func _start_shots() -> void:
	_next(Phase.SHOTS)
	_cell = _pick_cell()
	_shots = _plan()
	_vp = SubViewport.new()
	_vp.size = w.board.res
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.cull_mask = 0xFFFFF & ~NOT_IN_FEED
	_vp.add_child(_cam)
	_cam.current = true
	w.player.cam.cull_mask &= ~FEED_ONLY
	_hide(w.player.cam, _tools)  # pas de pioche qui flotte dans le plan


## Plan en cours : fondus, sous-titre au changement de plan, travelling de la caméra.
func _film() -> void:
	var i := floori(t / SHOT)
	if i >= _shots.size():
		_end_shots()
		return
	if i != _shot:
		_shot = i
		_cut(i)
	var k := t - i * SHOT
	BoardFeed.dim(w.board, clampf(minf(k, SHOT - k) / FADE, 0.0, 1.0))
	var s: Array = _shots[i]
	var pos: Vector3 = s[1].lerp(s[2], k / SHOT)
	var look: Vector3 = s[3].lerp(s[4], k / SHOT)
	_cam.global_transform = Transform3D(Basis(), w.level.to_global(pos)).looking_at(w.level.to_global(look), Vector3.UP)


## Changement de plan, dans le noir.
func _cut(i: int) -> void:
	_unstage()
	BoardFeed.show(w.board, _vp.get_texture(), _shots[i][0])
	match _shots[i][0]:
		"TUTORIAL_PICK_UP":
			_stage()
		"TUTORIAL_ELEVATOR":
			w.elevator.press("call")  # la porte s'ouvre devant la caméra


func _end_shots() -> void:
	_unstage()
	_restore(_tools)
	_vp.queue_free()
	var bye := tr("HAVE_FUN").split("\n", true, 1)  # première ligne en titre, la suite en sous-titre
	w.board.show_alert(bye[0], BG, UiKit.TEXT, bye[1] if bye.size() > 1 else "")
	if Settings.forced.has("hud"):  # le HUD revient avec le texte, et reste (sauf si H l'a déjà repris)
		Settings.set_value("hud", true)
	_next(Phase.BYE)


## Étage reconstruit en cours de route (console, sauvegarde changée) : rien ne doit rester derrière.
func _exit_tree() -> void:
	if is_instance_valid(_cellar):
		_cellar.queue_free()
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


func _plan() -> Array:
	var r := MineFloor.room_half(w.blocks.field.size)
	var b := w.blocks.cell_center(_cell)
	var col := w.collector.position  # adossé au mur gauche, gueule vers +x
	var term := Vector3(r, 0, 0)  # contre le mur droit, écran vers -x
	for c in w.level.get_children():
		if c is Terminal:
			term = c.position
	return [
		["TUTORIAL_BREAK", b + Vector3(-1.7, 1.5, -2.9), b + Vector3(-0.9, 1.1, -2.1), b + Vector3(0, 0.45, 0), b + Vector3(0, 0.5, 0)],
		["TUTORIAL_PICK_UP", b + Vector3(1.4, 1.9, -2.6), b + Vector3(0.8, 1.4, -1.9), b + Vector3(0, 0.0, 0.1), b + Vector3(0, 0.05, 0)],
		["TUTORIAL_SELL", col + Vector3(5.2, 2.4, -2.8), col + Vector3(3.6, 1.7, -1.7), col + Vector3(0.8, 0.95, 0), col + Vector3(0.8, 0.9, 0)],
		["TUTORIAL_UPGRADE", term + Vector3(-4.4, 2.0, 2.4), term + Vector3(-2.9, 1.6, 1.3), term + Vector3(0, 1.25, 0), term + Vector3(0, 1.3, 0)],
		["TUTORIAL_ELEVATOR", Vector3(0, 1.75, -r + 8.5), Vector3(0, 1.6, -r + 4.2), Vector3(0, 1.4, -r - 1.0), Vector3(0, 1.35, -r - 1.5)],
	]


## Plan du bloc cassé : le bloc disparaît pour la caméra, et ses pépites (même matériau, même nombre) jonchent le sol.
func _stage() -> void:
	var mat := "stone"
	var count := 7
	var views = w.blocks.views[_cell]
	for body in (views if views is Array else []):
		if is_instance_valid(body):
			_hide(body, _staged)
			var loot: Array = body.get_meta("loot")
			mat = loot[0][0]
			count = loot.size()
	_props = Node3D.new()
	add_child(_props)
	var c := w.blocks.cell_center(_cell)
	for k in count:
		var nub := MeshInstance3D.new()
		nub.mesh = w.cube(MineFloor.NUB)
		nub.material_override = w.material(Economy.color(mat))
		nub.layers = FEED_ONLY
		var a := randf() * TAU
		var d := randf_range(0.3, 0.95)
		nub.position = c + Vector3(cos(a) * d, MineFloor.NUB / 2, sin(a) * d)
		nub.rotation.y = randf() * TAU
		_props.add_child(nub)


func _unstage() -> void:
	_restore(_staged)
	if is_instance_valid(_props):
		_props.queue_free()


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
