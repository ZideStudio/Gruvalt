class_name SortTrial
extends RoomTrial
## « Tri des déchets » : dans un noir, un poste de tri (SortStation) se monte au milieu de la salle et le joueur s'y
## retrouve, figé (ni marche ni saut : la vue seule tourne, de ± YAW autour du tapis). Une file de pépites (trials.sort :
## count) arrive sur le tapis ; la première attend au poste d'examen : pépite normale, bouton vert (← ou gauche) : le
## tapis avance, elle file au mini-collecteur ; pépite de boss (rouge), bouton rouge (↑ ou avancer) : le vérin la jette
## au feu, puis le tapis avance ; il n'avance jamais seul. Sosies (decoys) : cuivre et adamantite. Une erreur coûte une
## vie (lives : erreurs permises), au-delà c'est perdu (en groupe : il trie jusqu'au bout, fail) ; tout trié avant la
## fin du décompte (time) : gagné. File tirée dans la graine de l'épreuve : la même pour tous en épreuve commune.

const DARK := 0.8  # noir du montage du poste (s)
const YAW := 1.2  # la vue tourne de tant de part et d'autre du tapis (rad)
const PITCH := -0.45  # regard posé sur le pupitre et le tapis au départ (rad)
const FLASH := 0.5  # écran rouge après une erreur (s)
const BAD := "red"
const ORES := ["stone", "copper", "iron", "cobalt", "thorium", "gold", "adamantite", "mithril"]
const LOOKALIKE := ["copper", "adamantite"]  # sosies de la rouge

var station: SortStation
var queue: Array[String] = []  # pépites à trier, dans l'ordre
var sorted := 0  # triées (bien ou mal)
var right := 0  # bien triées
var mistakes := 0
var left := 0.0
var _busy := 0.0  # le tapis bouge encore (s)
var _wanted := -1  # appui gardé pendant que le tapis bouge (0 : vert, 1 : rouge)
var _flash := 0.0


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "sort"
	dim = 0.3  # on voit le poste ; la lampe éclaire la pépite à trier


func begin() -> void:
	left = value("time") + DARK
	queue = _draw()
	blackout(_spawn, DARK)


## La file : count pépites, une part bad de pépites de boss, les bonnes tirées parmi tous les minerais, une part
## decoys parmi les sosies de la rouge.
func _draw() -> Array[String]:
	var n := int(value("count"))
	var bad := clampi(roundi(n * value("bad")), 1, n - 1)
	var out: Array[String] = []
	for k in n:
		if k < bad:
			out.append(BAD)
			continue
		var pool: Array = LOOKALIKE if share.rng.randf() < value("decoys") else ORES
		out.append(pool[share.rng.randi() % pool.size()])
	share.mix(out)
	return out


## Dans le noir : le poste, et le joueur à sa place, face au tapis.
func _spawn() -> void:
	station = SortStation.new()
	add_child(station)
	station.build(w, _press.bind(0), _press.bind(1))
	station.fill(queue.slice(0, SortStation.SLOTS))
	var p := w.player
	var face := station.global_rotation.y + PI  # le dos à la porte palière, face au tapis (+z du poste)
	p.global_position = station.to_global(SortStation.STAND) + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.rotation.y = face
	p.cam.rotation.x = PITCH
	p.pace = 0.0
	p.grounded = true
	p.yaw_center = face
	p.yaw_half = YAW


## Bouton vert (0) ou rouge (1), au clic, à E ou au raccourci ; gardé si le tapis bouge encore.
func _press(k: int) -> void:
	if phase != Phase.PLAY or station == null or sorted >= queue.size():
		return
	if _busy > 0.0:
		_wanted = k
		return
	_sort(k == 1)


func _sort(burn: bool) -> void:
	var id := queue[sorted]
	sorted += 1
	var next := queue[sorted + SortStation.SLOTS - 1] if sorted + SortStation.SLOTS - 1 < queue.size() else ""
	if burn:
		station.burn(next)
		_busy = SortStation.PUSH * 0.5 + SortStation.STEP
	else:
		station.keep(next)
		_busy = SortStation.STEP
	if (id == BAD) == burn:
		right += 1
	else:
		mistakes += 1
		_flash = FLASH
		w.sfx.ui("error", -4.0)
		if mistakes > int(value("lives")) and fail():
			return
	if sorted >= queue.size():
		end(true)


func _unhandled_input(e: InputEvent) -> void:
	if phase != Phase.PLAY or station == null or w.player.locked or w.player.menu_open:
		return
	var k := -1
	if e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode == KEY_UP or e.keycode == KEY_UP):
		k = 1
	elif e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode == KEY_LEFT or e.keycode == KEY_LEFT):
		k = 0
	elif e.is_action_pressed("forward"):
		k = 1
	elif e.is_action_pressed("left"):
		k = 0
	if k >= 0:
		get_viewport().set_input_as_handled()
		station.press(k)


func play(delta: float) -> void:
	left -= delta
	_flash = maxf(_flash - delta, 0.0)
	var bg := SCREEN_RED if _flash > 0.0 else SCREEN_ORANGE
	var lives := maxi(int(value("lives")) - mistakes, 0)
	screen(clock(left), bg, WHITE, false, tr("TRIAL_SORT") % [sorted, queue.size(), lives])
	if station == null:
		return
	if _busy > 0.0:
		_busy -= delta
		if _busy <= 0.0 and _wanted >= 0:
			var k := _wanted
			_wanted = -1
			_sort(k == 1)
			if phase != Phase.PLAY:
				return
	if left <= 0.0:
		end(false)


## Classement (TrialScore) : réussi, le temps mis ; raté, les pépites bien triées.
func result() -> Vector2:
	return Vector2(play_time, 0.0) if won else Vector2(right, 0.0)


## Fin : le joueur est rendu à ses jambes ; le poste disparaît dans le noir de la fin.
func stop() -> void:
	var p := w.player
	p.pace = 1.0
	p.grounded = false
	p.yaw_half = -1.0
	if is_instance_valid(station):
		station.fire.hush()
	if exiting:
		return
	undo_at_end(_clear)


func _clear() -> void:
	if is_instance_valid(station):
		station.queue_free()
	station = null
