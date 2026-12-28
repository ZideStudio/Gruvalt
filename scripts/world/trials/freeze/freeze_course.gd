class_name FreezeCourse
extends Node3D
## Parcours de « 1, 2, 3 soleil » (enfant de FreezeTrial, à son origine : mêmes coordonnées) : blocs de la grille sur un
## treillis entre le départ et la ligne d'arrivée, chemin garanti, et la ligne (croix qui clignotent, lampes au ras du
## sol). Places tirées au hasard de l'épreuve (TrialShare) : les mêmes chez tous en épreuve commune ; minerais de l'étage.

const CELL := 1.5  # treillis des blocs (m) : deux cases voisines occupées font un mur (jour plus étroit que le joueur)
const BLOCK := MineFloor.CELL  # les blocs de la grille
const MARGIN := 1.5  # marge aux murs (m)
const CROSS_GAP := 2.0  # écart des croix de la ligne d'arrivée (m)
const CROSS_SIZE := 1.6  # croix de la ligne, plus grandes que celles du balisage
const LINE_BLINK := 0.7  # clignotement de la ligne (s)
const LINE_GLOW := Vector2(0.4, 7.0)  # éclat de la ligne, éteinte et allumée (bien plus que le balisage : vue de loin)
const LAMP_GAP := 7.0  # une lampe au ras du sol tous les tant de mètres le long de la ligne
const CLEAR := Vector3(BLOCK, 1.6, BLOCK)  # case libre : rien de solide au-dessus
const FACES := [0, 1, 3, 4, 5]  # pépites sur les côtés et le dessus (Blocks.model)

var w: MineFloor
var rocks: Array[StaticBody3D] = []
var _crosses: Array[MultiMeshInstance3D] = []
var _line_mat: StandardMaterial3D  # croix de la ligne d'arrivée : elles clignotent
var _lamps: Array[OmniLight3D] = []


## Les blocs, puis la ligne ; r : demi-côté de la salle.
func build(trial: FreezeTrial, r: float) -> void:
	_place_rocks(trial, r)
	_line(r, trial._goal)


## Blocs sur un treillis entre le départ et la ligne, hors du mobilier ; une case qui couperait tout chemin du départ à
## la ligne reste vide (parcours en largeur, voisins par les côtés).
func _place_rocks(trial: FreezeTrial, r: float) -> void:
	var cols := floori((r - MARGIN) * 2.0 / CELL)
	var z0 := trial._start.z + CELL * 1.25
	var rows := floori((trial._goal - CELL - z0) / CELL) + 1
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
	trial.share.mix(free)  # au hasard de l'épreuve : les mêmes places chez tous en épreuve commune
	var want := roundi(free.size() * trial.value("obstacles"))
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
	rocks.append(body)


## Les croix du balisage quittent le centre pour la seule ligne d'arrivée : une croix tous les CROSS_GAP mètres, plus
## grandes, qui clignotent et luisent bien plus fort (vues de loin), quelques lampes au ras du sol.
func _line(r: float, goal: float) -> void:
	_line_mat = w.material(FloorLights.CROSS_COLOR, true).duplicate()
	var line: Array[Vector2] = []
	var x := -r + MARGIN
	while x <= r - MARGIN:
		line.append(Vector2(x, goal))
		x += CROSS_GAP
	for l in w.rig.get("cross_layers", []):
		l.visible = false
	_crosses = FloorLights.draw(w, line, _line_mat, self, CROSS_SIZE)
	var lamps := maxi(roundi((r - MARGIN) * 2.0 / LAMP_GAP), 2)
	for k in lamps:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(lerpf(-r + MARGIN, r - MARGIN, (k + 0.5) / lamps), 0.4, goal)
		lamp.light_color = FloorLights.CROSS_COLOR
		lamp.omni_range = 3.5
		lamp.light_volumetric_fog_energy = 0.0
		lamp.light_cull_mask = MineFloor.ROOM_LIGHTS
		add_child(lamp)
		_lamps.append(lamp)
	blink()


## La ligne d'arrivée clignote : croix et lampes ensemble.
func blink() -> void:
	if _line_mat == null:
		return
	var k := smoothstep(-0.3, 0.3, sin(Time.get_ticks_msec() / 1000.0 * TAU / LINE_BLINK))
	_line_mat.emission_energy_multiplier = lerpf(LINE_GLOW.x, LINE_GLOW.y, k)
	for lamp in _lamps:
		lamp.light_energy = 1.6 * k


## Ligne défaite, balisage rendu (noir de la fin).
func undo() -> void:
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
