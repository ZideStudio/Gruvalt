class_name FreezeEvent
extends RoomEvent
## « 1, 2, 3 soleil » : dans le noir, des blocs de la grille (minerais de l'étage, un de haut) tombent partout entre
## le départ et l'arrivée (on les entend), une fois le joueur repoussé devant la porte palière (sans téléportation :
## PlayerMovement.push), et les croix du côté du grand
## écran forment une ligne d'arrivée en travers de la salle. Ni saut ni glissade (Player.grounded), marche ralentie
## (events.freeze : slow) : on avance à pied, en zigzag entre les blocs. Sur le grand écran (BoardFreeze), le boss en
## 3D compte de dos, à un rythme au hasard, puis « soleil » : il se retourne, visage fâché, et toutes les caméras
## fixent le joueur ; passé le temps de réagir (grace), le moindre pas est vu. Repéré :
## une vie de moins (events.freeze : lives ; au niveau 3, une seule), il se retourne et le joueur est ramené au
## départ en reprenant son propre chemin à l'envers (là où les blocs le laissent passer). La ligne franchie avant la fin du temps : gagné. Au niveau 3, il feint parfois de se retourner.

const RAIN := 1.0  # les blocs tombent du plafond l'un après l'autre, sur tant de secondes, dans le noir
const FALL := 0.55  # chute d'un bloc depuis le plafond (s)
const SETTLE := 0.4  # du dernier bloc posé à la lumière (s)
const HOP := 2.5  # petit saut de la poussée (m/s)
const CRUMB := 0.4  # un point du chemin tous les tant de mètres
const LEAD := 0.8  # de la lumière au premier chiffre (s)
const START := 3.0  # départ : à cette distance du mur de la gaine (m)
const FINISH := 6.0  # ligne d'arrivée : à cette distance du mur de l'écran (m)
const CELL := 1.5  # treillis des blocs (m) : deux cases voisines occupées font un mur (jour plus étroit que le joueur)
const BLOCK := MineFloor.CELL  # les blocs de la grille
const MARGIN := 1.5  # marge aux murs (m)
const CROSS_GAP := 2.0  # écart des croix de la ligne d'arrivée (m)
const CROSS_SIZE := 1.6  # croix de la ligne, plus grandes que celles du balisage
const LINE_BLINK := 0.7  # clignotement de la ligne (s)
const LINE_GLOW := Vector2(0.4, 7.0)  # éclat de la ligne, éteinte et allumée (bien plus que le balisage : vue de loin)
const LAMP_GAP := 7.0  # une lampe au ras du sol tous les tant de mètres le long de la ligne
const TURN := 0.25  # le boss se retourne (s)
const BLUFF := 0.35  # feinte : il ne se retourne qu'à moitié
const TOLERANCE := 0.12  # déplacement permis sous son regard (m)
const ANGRY := 1.2  # le boss fâché, le joueur repéré (s)
const CLEAR := Vector3(BLOCK, 1.6, BLOCK)  # case libre : rien de solide au-dessus
const FACES := [0, 1, 3, 4, 5]  # pépites sur les côtés et le dessus (Blocks.model)

enum Step { PUSH, WAIT, COUNT, TURN, WATCH, BACK, CAUGHT }

var step := Step.WAIT
var left := 0.0
var lives := 1
var lives_max := 1
var view := 0.0  # 0 : dos du boss, 1 : sa face
var word := ""  # grand mot de l'écran : chiffre, soleil, repéré
var _t := 0.0  # temps dans l'étape (s)
var _gap := 0.0  # durée de l'étape en cours (s)
var _count := 0  # chiffres annoncés
var _bluff := false  # feinte en cours
var _bluffed := false  # une feinte par décompte
var _since := 0.0  # depuis le « soleil » (s)
var _anchor := Vector3.INF  # place du joueur quand le regard commence à compter
var _back := false  # repéré : renvoyé au départ une fois le boss retourné
var _start := Vector3.ZERO
var _goal := 0.0  # z de la ligne d'arrivée
var _running := false  # le temps compte (après la mise en place)
var _trail: Array[Vector3] = []  # chemin du joueur depuis le départ (coordonnées de l'étage)
var _rocks: Array[StaticBody3D] = []
var _crosses: Array[MultiMeshInstance3D] = []
var _line_mat: StandardMaterial3D  # croix de la ligne d'arrivée : elles clignotent
var _lamps: Array[OmniLight3D] = []


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "freeze"
	dim = 0.3


func begin() -> void:
	var r := MineFloor.room_half(Economy.grid_size(w.level_floor))
	_start = Vector3(0, 0, -r + START)
	_goal = r - FINISH
	left = value("time")
	lives_max = int(value("lives"))
	lives = lives_max
	w.player.grounded = true
	w.player.pace = 1.0 / value("slow")
	w.board.show_freeze(self)
	_glow(SCREEN_GREEN)
	_black(true)
	_shove([to_global(_start)], _setup.bind(r))


## Une poussée vers le départ, le long de points (globaux) : secousse, souffle, petit saut, puis l'élan s'éteint au
## bout (PlayerMovement.push) ; done à l'arrivée.
func _shove(points: Array, done: Callable) -> void:
	_go(Step.PUSH)
	var p := w.player
	p.shake(0.8, 0.35)
	w.sfx.ui("whoosh", -2.0)
	if p.is_on_floor():
		p.velocity.y = HOP
	p.motion.push(points, done)


## Joueur arrivé au départ, dans le noir : les blocs tombent du plafond l'un après l'autre (on les entend), la ligne
## d'arrivée se forme, puis la lumière revient et le décompte commence.
func _setup(r: float) -> void:
	_place_rocks(r)
	_line(r)
	_trail = [_start]
	var loud := 0
	for body in _rocks:
		var y := body.position.y
		body.position.y = MineFloor.HEIGHT + BLOCK
		body.collision_layer = 0
		var drop := body.create_tween()
		drop.tween_interval(randf() * RAIN)
		drop.tween_property(body, "position:y", y, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		drop.tween_callback(_landed.bind(body, loud < 10))
		loud += 1
	var tw := create_tween()
	tw.tween_interval(RAIN + FALL + SETTLE)
	tw.tween_callback(relight)
	tw.tween_callback(_black.bind(false))
	tw.tween_callback(func():
		_running = true
		_wait(LEAD))


## Repéré : ramené au départ en reprenant son chemin à l'envers.
func _rewind() -> void:
	var back: Array[Vector3] = []
	for k in range(_trail.size() - 1, -1, -1):
		back.append(to_global(_trail[k]))
	_shove(back, func():
		_trail = [_start]
		_wait(LEAD))


## Un bloc tombé du plafond se pose : solide, un choc (quelques-uns seulement), de la poussière.
func _landed(body: StaticBody3D, loud: bool) -> void:
	body.collision_layer = 1
	if loud:
		w.sfx.at("land", body.global_position, -6.0)
		w.dust(body.global_position + Vector3.DOWN * BLOCK * 0.4, MineFloor.GREY)


func play(delta: float) -> void:
	if _running:
		left -= delta
	_t += delta
	_blink()
	if step in [Step.WAIT, Step.COUNT, Step.TURN, Step.WATCH]:
		var p := to_local(w.player.global_position)
		if _trail.is_empty() or p.distance_to(_trail.back()) >= CRUMB:
			_trail.append(p)
	match step:
		Step.WAIT:
			if _t >= _gap:
				_counting()
		Step.COUNT:
			if _t >= _gap:
				_tick()
		Step.TURN:
			_since += delta
			if _bluff:
				view = BLUFF * sin(minf(_t / (TURN * 2.0), 1.0) * PI)
				if _t >= TURN * 2.0:
					_bluff = false
					_go(Step.COUNT, randf_range(value("count_min"), value("count_max")))
			else:
				view = minf(_t / TURN, 1.0)
				_watch()
				if step == Step.TURN and _t >= TURN:
					_go(Step.WATCH, randf_range(value("watch_min"), value("watch_max")))
		Step.WATCH:
			_since += delta
			_watch()
			if step == Step.WATCH and _t >= _gap:
				_turn_back()
		Step.BACK:
			view = 1.0 - minf(_t / TURN, 1.0)
			if _t >= TURN:
				if _back:
					_back = false
					_rewind()
				else:
					_counting()
		Step.CAUGHT:
			if _t >= ANGRY:
				if lives <= 0:
					end(false)
					return
				_turn_back()
	if not step in [Step.CAUGHT, Step.PUSH] and to_local(w.player.global_position).z >= _goal:
		end(true)
	elif left <= 0.0:
		end(false)


func _go(s: Step, gap := 0.0) -> void:
	step = s
	_t = 0.0
	_gap = gap


func _wait(time: float) -> void:
	word = ""
	view = 0.0
	_go(Step.WAIT, time)


## Nouveau décompte, de dos.
func _counting() -> void:
	_count = 0
	_bluffed = false
	word = ""
	_glow(SCREEN_GREEN)
	_go(Step.COUNT, randf_range(value("count_min"), value("count_max")))


## Chiffre suivant (à un rythme au hasard), ou le « soleil » : il se retourne. Avant le 3, parfois une feinte.
func _tick() -> void:
	if _count == 2 and not _bluffed and randf() < value("bluff"):
		_bluffed = true
		_bluff = true
		_go(Step.TURN)
		w.sfx.ui("whoosh", -12.0)
		return
	_count += 1
	if _count <= 3:
		word = str(_count)
		w.sfx.ui("step", -6.0)
		_go(Step.COUNT, randf_range(value("count_min"), value("count_max")))
		return
	word = tr("EVENT_FREEZE_SUN")
	_since = 0.0
	_anchor = Vector3.INF
	w.cams.stare = true
	_glow(SCREEN_RED)
	w.sfx.ui("whoosh", -4.0)
	_go(Step.TURN)


## Sous son regard, passé grace (et une fois retourné) : le moindre pas depuis ce moment est vu.
func _watch() -> void:
	if _since < maxf(value("grace"), TURN):
		return
	var p := to_local(w.player.global_position)
	if _anchor == Vector3.INF:
		_anchor = p
	elif Vector2(p.x - _anchor.x, p.z - _anchor.z).length() > TOLERANCE:
		_caught()


func _caught() -> void:
	lives -= 1
	word = tr("EVENT_FREEZE_CAUGHT")
	_back = lives > 0
	w.sfx.ui("error", -2.0)
	_go(Step.CAUGHT)


func _turn_back() -> void:
	word = ""
	w.cams.stare = false
	w.sfx.ui("whoosh", -10.0)
	_go(Step.BACK)


func _glow(c: Color) -> void:
	if c != _led:
		_led = c
		w.board.leds(true, c)


## Blocs sur un treillis entre le départ et la ligne, hors du mobilier ; une case qui couperait tout chemin du départ à
## la ligne reste vide (parcours en largeur, voisins par les côtés).
func _place_rocks(r: float) -> void:
	var cols := floori((r - MARGIN) * 2.0 / CELL)
	var z0 := _start.z + CELL * 1.25
	var rows := floori((_goal - CELL - z0) / CELL) + 1
	if cols < 2 or rows < 2:
		return
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = CLEAR
	q.shape = shape
	q.collision_mask = 1 | 2  # ni sur le mobilier, ni sur le joueur
	var at := func(i: int, j: int) -> Vector3: return Vector3((i - (cols - 1) / 2.0) * CELL, 0, z0 + j * CELL)
	var full := {}  # Vector2i -> true : case occupée (bloc ou mobilier)
	var free := []
	for i in cols:
		for j in rows:
			q.transform = Transform3D(Basis(), to_global(at.call(i, j) + Vector3.UP * (CLEAR.y / 2.0 + 0.1)))
			if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				free.append(Vector2i(i, j))
			else:
				full[Vector2i(i, j)] = true
	free.shuffle()
	var want := roundi(free.size() * value("obstacles"))
	for c in free:
		if want <= 0:
			break
		full[c] = true
		if _path(full, cols, rows):
			want -= 1
			_rock(at.call(c.x, c.y))
		else:
			full.erase(c)


## Une case libre de la première rangée mène-t-elle à une case libre de la dernière ?
func _path(full: Dictionary, cols: int, rows: int) -> bool:
	var seen := {}
	var todo := []
	for i in cols:
		if not full.has(Vector2i(i, 0)):
			todo.append(Vector2i(i, 0))
			seen[Vector2i(i, 0)] = true
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if c.y == rows - 1:
			return true
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if n.x >= 0 and n.x < cols and n.y >= 0 and n.y < rows and not full.has(n) and not seen.has(n):
				seen[n] = true
				todo.append(n)
	return false


## Bloc de la grille (minerai tiré aux réglages de l'étage), posé un peu de travers ; ni cassable ni ramassable.
func _rock(p: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = p + Vector3(w.rng.randf_range(-0.08, 0.08), BLOCK / 2.0, w.rng.randf_range(-0.08, 0.08))
	body.rotation.y = w.rng.randf_range(-0.1, 0.1)
	var vis := Blocks.model(w, Economy.roll_material(w.blocks.spec, w.rng), FACES)
	body.set_meta("shade", vis.get_meta("shade"))  # éclat des débris quand il s'effondre
	body.add_child(vis)
	var col := CollisionShape3D.new()
	col.shape = w.shape(BLOCK)
	body.add_child(col)
	add_child(body)
	_rocks.append(body)


## Les croix du balisage quittent le centre pour la seule ligne d'arrivée : une croix tous les CROSS_GAP mètres, plus
## grandes, qui clignotent et luisent bien plus fort (vues de loin), quelques lampes au ras du sol.
func _line(r: float) -> void:
	_line_mat = w.material(FloorLights.CROSS_COLOR, true).duplicate()
	var line: Array[Vector2] = []
	var x := -r + MARGIN
	while x <= r - MARGIN:
		line.append(Vector2(x, _goal))
		x += CROSS_GAP
	for l in w.rig.get("cross_layers", []):
		l.visible = false
	_crosses = FloorLights.draw(w, line, _line_mat, self, CROSS_SIZE)
	var lamps := maxi(roundi((r - MARGIN) * 2.0 / LAMP_GAP), 2)
	for k in lamps:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(lerpf(-r + MARGIN, r - MARGIN, (k + 0.5) / lamps), 0.4, _goal)
		lamp.light_color = FloorLights.CROSS_COLOR
		lamp.omni_range = 3.5
		lamp.light_volumetric_fog_energy = 0.0
		lamp.light_cull_mask = MineFloor.ROOM_LIGHTS
		add_child(lamp)
		_lamps.append(lamp)
	_blink()


## La ligne d'arrivée clignote : croix et lampes ensemble.
func _blink() -> void:
	if _line_mat == null:
		return
	var k := smoothstep(-0.3, 0.3, sin(Time.get_ticks_msec() / 1000.0 * TAU / LINE_BLINK))
	_line_mat.emission_energy_multiplier = lerpf(LINE_GLOW.x, LINE_GLOW.y, k)
	for lamp in _lamps:
		lamp.light_energy = 1.6 * k


## Contrôles rendus ; les blocs s'effondrent, la ligne est défaite dans le noir de la fin.
func stop() -> void:
	w.player.grounded = false
	w.player.pace = 1.0
	w.player.motion.push([])
	BlockDamage.crumble(w, _rocks)  # les blocs s'effondrent l'un après l'autre
	_rocks.clear()
	w.cams.stare = false
	w.board.freeze = null
	undo_at_end(_undo)


func _undo() -> void:
	for lamp in _lamps:
		lamp.queue_free()
	_lamps.clear()
	_line_mat = null
	for l in _crosses:
		l.queue_free()
	_crosses.clear()
	for l in w.rig.get("cross_layers", []):
		if is_instance_valid(l):
			l.visible = true
