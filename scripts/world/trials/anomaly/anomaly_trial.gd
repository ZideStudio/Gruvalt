class_name AnomalyTrial
extends RoomTrial
## « Trouvez l'anomalie » : la salle, que le joueur connaît par cœur, change dans un noir dès le départ (Anomalies :
## count anomalies, la seule difficulté) et la lumière revient, en plein. Il faut viser chacune et
## cliquer (action principale ou E, de toute distance : Player.pointer) avant la fin du temps (time) ; un clic à côté
## coûte miss secondes. Trouvée : une lueur verte l'entoure. Perdu : celles qui manquaient s'allument en rouge. Tout
## est remis en place dans le noir de la fin.

const DARK := 0.8  # noir du changement de décor (s)
const RAY := 80.0  # portée du clic (m) : toute la salle
const FLASH := 0.4  # écran rouge d'un clic à côté, vert d'une trouvaille (s)

enum Step { SWAP, FIND }

var step := Step.SWAP
var left := 0.0
var anomalies: Anomalies
var zones := []  # anomalies pas encore trouvées : {id, zones (Array[AABB])}
var found := 0
var total := 0
var _flash := 0.0
var _hit := false  # dernier flash : trouvaille (vert) ou clic à côté (rouge)
var _glows: Array[MeshInstance3D] = []


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "anomaly"
	dim = 1.0  # on voit tout
	sight = true


func begin() -> void:
	anomalies = Anomalies.new(w, self)
	left = DARK
	blackout(_swap, DARK)


func play(delta: float) -> void:
	left -= delta
	_flash -= delta
	match step:
		Step.SWAP:
			if left <= 0.0:
				step = Step.FIND
				left = value("time")
				w.player.pointer = _click
				if total == 0:  # rien n'a pu changer ici
					end(true)
		Step.FIND:
			var bg := SCREEN_BLUE
			if _flash > 0.0:
				bg = SCREEN_GREEN if _hit else SCREEN_RED
			var sub := tr("TRIAL_ANOMALY_FIND") + "  ·  " + clock(left)
			screen("%d / %d" % [found, total], bg, WHITE, false, sub)
			if left <= 0.0:
				end(false)


## Classement (TrialScore) : réussie, le temps de recherche (clics à côté compris) ; ratée, les anomalies trouvées.
func result() -> Vector2:
	return Vector2(value("time") - left, 0.0) if won else Vector2(found, 0.0)


func _swap() -> void:
	zones = anomalies.pick(int(value("count")))
	total = zones.size()


## Clic : le segment de la caméra au premier obstacle traverse-t-il une anomalie pas encore trouvée ?
func _click() -> void:
	if phase != Phase.PLAY or step != Step.FIND:
		return
	var cam := w.player.cam
	var from := cam.global_position
	var to := from - cam.global_basis.z * RAY
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var a := to_local(from)
	var b := to_local(hit.position if hit else to)
	for k in zones.size():
		if zones[k].zones.any(func(z: AABB) -> bool: return z.intersects_segment(a, b) != null):
			_glow(zones[k].zones, RoomTrial.GREEN)
			zones.remove_at(k)
			found += 1
			_hit = true
			_flash = FLASH
			w.sfx.ui("upgrade", -6.0)
			if zones.is_empty():
				end(true)
			return
	left -= value("miss")
	_hit = false
	_flash = FLASH
	w.sfx.ui("error", -4.0)


## Lueur autour de chaque zone d'une anomalie : verte trouvée, rouge manquée.
func _glow(boxes: Array, c: Color) -> void:
	var mat := w.material(c, true).duplicate() as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(c, 0.25)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	for z: AABB in boxes:
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.box(z.size)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = z.get_center()
		add_child(mi)
		_glows.append(mi)


## Clic rendu ; perdu, les anomalies manquées s'allument ; tout est défait dans le noir de la fin.
func stop() -> void:
	w.player.pointer = Callable()
	if not won:
		for z in zones:
			_glow(z.zones, RoomTrial.ORANGE.lerp(Color.RED, 0.6))
		if not zones.is_empty():
			AdminConsole.note("Anomalies manquées : " + ", ".join(PackedStringArray(zones.map(func(z): return Anomalies.DEV[z.id]))))
	undo_at_end(_undo)


func _undo() -> void:
	if anomalies:
		anomalies.restore()
	for g in _glows:
		g.queue_free()
	_glows.clear()
