class_name CubeTrial
extends RoomTrial
## « Reproduis le cube », en ROUNDS manches de la plus facile à la plus dure (trials.cube : par niveau, une valeur par
## manche). Chaque manche : dans un noir, une structure de blocs déjà taillée (CubePlan : mur plat au niveau 1, mur de
## deux blocs d'épaisseur au niveau 2, cube de 3 au niveau 3) apparaît au milieu de la salle ; le joueur l'observe (look
## s, on peut tourner autour). Noir : elle revient pleine, au même endroit ; il faut y casser les mêmes blocs (hits coups
## chacun, le premier fissure et prévient ; jamais de frappe continue : TrialBlocks manual) avant la fin du décompte de
## la manche (time). Modèle reproduit : manche suivante, gagné après la dernière. Un bloc cassé hors du modèle : perdu
## sur-le-champ (en groupe, il continue jusqu'au bout : fail) ; perdu, les erreurs de la manche s'affichent pendant
## « ÉCHEC » (CubeMarks). Les minerais des blocs, tirés une fois, sont les mêmes partout : des repères. Manches tirées
## d'avance dans la graine : les mêmes pour tous en épreuve commune.

const DARK := 0.8  # noir de chaque bascule (s)
const AWAY := 2.0  # le joueur, pris dans la structure qui apparaît, en est sorti à tant devant elle (m)
const ROUNDS := 3

enum Stage { WAIT, LOOK, SWAP, CARVE }

var plans: Array[CubePlan] = []  # une par manche
var plan: CubePlan  # celle de la manche en cours
var turn := 0  # manche en cours, de 0 à ROUNDS - 1
var stage := Stage.WAIT
var left := 0.0
var right := 0  # blocs du modèle cassés dans la manche
var total := 0  # dans toutes les manches (classement)
var wrong: Array[Vector3i] = []
var _root: Node3D
var _ores := {}  # case -> minerai
var _bodies := {}  # case -> bloc encore debout


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "cube"
	dim = 0.35  # il faut bien voir la structure
	sight = true


func begin() -> void:
	for r in ROUNDS:
		plans.append(CubePlan.make(level, int(_at("count", r)), int(_at("deep", r)), share))
	plan = plans[0]
	for c in plan.cells:
		_ores[c] = Economy.roll_material(w.blocks.spec, w.rng)
	blackout(_model, DARK)


## Réglage de la manche r (balance.json : trials.cube.<key>, par niveau une liste d'une valeur par manche).
func _at(key: String, r: int) -> float:
	var v = Economy.data.trials[kind][key]
	if v is Array:
		v = v[clampi(level, 1, v.size()) - 1]
	return float(v[mini(r, v.size() - 1)] if v is Array else v)


## Dans le noir : la structure taillée, à observer.
func _model() -> void:
	_build(false)
	stage = Stage.LOOK
	left = _at("look", turn)


## Dans le noir : la même, pleine et cassable.
func _full() -> void:
	_build(true)
	stage = Stage.CARVE
	left = _at("time", turn)


## La structure : pleine (cassable, à tailler) ou déjà taillée (le modèle, intouchable) ; le joueur qui s'y trouve en
## est sorti, devant elle.
func _build(full: bool) -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	_bodies.clear()
	_root = Node3D.new()
	add_child(_root)
	var hits := int(value("hits")) if full else 0
	for c in plan.cells:
		if not full and plan.holes.has(c):
			continue
		var b := TrialBlocks.make(w, _root, plan.at(c), hits, _broken if full else Callable(), _ores[c], true, true)
		b.set_meta("cube_cell", c)
		_bodies[c] = b
	var p := w.player
	var me := w.level.to_local(p.global_position)
	var half := Vector2(plan.size.x, plan.size.z) * MineFloor.CELL / 2.0 + Vector2.ONE * 0.6
	if absf(me.x) < half.x and absf(me.z) < half.y:
		p.global_position = w.level.to_global(Vector3(me.x, 0.05, -half.y - AWAY))
		p.velocity = Vector3.ZERO


func _broken(body: Node3D) -> void:
	var c: Vector3i = body.get_meta("cube_cell")
	_bodies.erase(c)
	if phase != Phase.PLAY or stage != Stage.CARVE:
		return
	if plan.holes.has(c):
		right += 1
		total += 1
		if right >= plan.holes.size():
			_cleared()
		return
	wrong.append(c)
	w.sfx.ui("error", -4.0)
	fail()


## Manche réussie : la suivante, son modèle dans un noir ; après la dernière, gagné.
func _cleared() -> void:
	if turn + 1 >= ROUNDS:
		end(true)
		return
	turn += 1
	plan = plans[turn]
	right = 0
	wrong.clear()
	stage = Stage.SWAP
	w.sfx.ui("upgrade", -8.0)
	blackout(_model, DARK)


func play(delta: float) -> void:
	var at := "  ·  %d/%d" % [turn + 1, ROUNDS]
	match stage:
		Stage.LOOK:
			left -= delta
			screen(clock(left), SCREEN_BLUE, WHITE, false, tr("TRIAL_CUBE_LOOK") + at)
			if left <= 0.0:
				stage = Stage.SWAP
				blackout(_full, DARK)
		Stage.CARVE:
			left -= delta
			screen(clock(left), SCREEN_ORANGE, WHITE, false, tr("TRIAL_CUBE") % [right, plan.holes.size()] + at)
			if left <= 0.0:
				end(false)


## Classement (TrialScore) : réussi, le temps mis ; raté, les bons blocs cassés, toutes manches.
func result() -> Vector2:
	return Vector2(play_time, 0.0) if won else Vector2(total, 0.0)


## Fin : les erreurs de la manche restent à voir pendant « ÉCHEC » ; la structure disparaît dans le noir de la fin.
func stop() -> void:
	if exiting:
		return
	if not won and stage == Stage.CARVE and is_instance_valid(_root):
		var missed := plan.holes.keys().filter(func(c: Vector3i) -> bool: return _bodies.has(c))
		var marks := CubeMarks.new()
		_root.add_child(marks)
		marks.build(plan, wrong, missed)
	undo_at_end(_clear)


func _clear() -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	_root = null
