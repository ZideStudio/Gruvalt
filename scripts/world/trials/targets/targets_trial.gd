class_name TargetsTrial
extends RoomTrial
## « Touchez les cibles » : comme pour « remplissez l'ascenseur », les pépites partent en poussière (wipe) et une dalle
## complète retombe de l'extracteur. Des cibles (WallTarget) s'allument sur les murs, tous sauf celui du grand écran,
## rétroéclairées en rouge (trials.targets : count, réparties à tour de rôle sur les trois murs). Il faut miner,
## aspirer, puis toucher chacune d'une pépite expulsée par l'aspistolet (VacuumGun.expelled) : touchée, elle passe au
## vert. Toutes avant la fin du décompte (time) : gagné. Les pépites expulsées ne sont suivies que le temps de leur vol.

const LOW := 3.0  # bas des cibles : au-dessus des fenêtres et du mobilier (m)
const HIGH := 5.5  # haut des cibles (m)
const CORNER := 3.0  # marge aux coins de la salle (m)
const DOOR := 2.5  # ni au-dessus de la porte palière ni sur le panneau EXIT (demi-largeur, m)
const SPACING := 2.6  # écart minimal entre deux cibles (m)
const TRIES := 30  # emplacements essayés par cible et par mur
const LIFE := 4.0  # suivi d'une pépite expulsée (s)
const FLASH := 0.5  # écran vert après une cible touchée (s)
const CLEAR := Vector3(1.4, 1.4, 0.6)  # rien ne dépasse du mur devant une cible (épaisseur : profondeur)

var targets: Array[WallTarget] = []
var shots := []  # [pépite, position précédente (coordonnées de l'étage), âge (s)]
var hits := 0
var left := 0.0
var _flash := 0.0


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "targets"
	dim = 0.3  # assez pour miner ; le rétroéclairage des cibles ressort


func _ready() -> void:
	super()
	set_physics_process(false)  # seulement tant que des pépites expulsées volent


func begin() -> void:
	venue.wipe()
	w.blocks.reload()
	left = value("time")
	_place(int(value("count")))
	w.player.vac.expelled.connect(_on_shot)


## Cibles à tour de rôle sur les trois murs (gaine, côtés ; dans un ordre tiré au hasard), hors des coins, de la porte
## palière et de tout ce qui dépasse du mur, assez loin les unes des autres ; un mur plein, le suivant.
func _place(count: int) -> void:
	var r := MineFloor.ROOM_HALF
	var walls := [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK]  # normales qui sortent des murs : gauche, droit, gaine
	share.mix(walls)
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = CLEAR
	q.shape = shape
	q.collision_mask = 1
	for k in count:
		for turn in walls.size():
			var n: Vector3 = walls[(k + turn) % walls.size()]
			var p := _spot(n, r, q)
			if p != Vector3.INF:
				var tg := WallTarget.new()
				add_child(tg)
				tg.setup(w, p, n)
				targets.append(tg)
				break


## Point libre du mur de normale n (coordonnées de l'étage), ou Vector3.INF.
func _spot(n: Vector3, r: float, q: PhysicsShapeQueryParameters3D) -> Vector3:
	var along := n.cross(Vector3.UP)
	q.transform = Transform3D(Basis.looking_at(-n), Vector3.ZERO)
	for attempt in TRIES:
		var a := share.rng.randf_range(-r + CORNER, r - CORNER)
		if n == Vector3.BACK and absf(a) < DOOR:
			continue
		var p := -n * r + along * a + Vector3.UP * share.rng.randf_range(LOW, HIGH)
		if targets.any(func(tg): return tg.position.distance_to(p) < SPACING):
			continue
		q.transform.origin = to_global(p + n * (CLEAR.z / 2.0 + 0.1))
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return p
	return Vector3.INF


func _on_shot(f: Fragment) -> void:
	if phase != Phase.PLAY:
		return
	shots.append([f, to_local(f.global_position), 0.0])
	set_physics_process(true)


## Chaque pépite expulsée, d'une image à l'autre : franchit-elle une cible encore rouge ?
func _physics_process(delta: float) -> void:
	var flying := []
	for s in shots:
		var f: Fragment = s[0]
		s[2] += delta
		if not f.active or s[2] > LIFE:
			continue
		var p := to_local(f.global_position)
		var tg: WallTarget = null
		for c in targets:
			if not c.lit and c.struck(s[1], p):
				tg = c
				break
		if tg != null:
			_hit(tg)
			if phase != Phase.PLAY:
				return
			continue
		s[1] = p
		flying.append(s)
	shots = flying
	set_physics_process(not shots.is_empty())


func _hit(tg: WallTarget) -> void:
	tg.hit(w)
	hits += 1
	_flash = FLASH
	w.sfx.ui("upgrade", -8.0)
	if hits >= targets.size():
		end(true)


## Classement (TrialScore) : réussie, le temps mis ; ratée, les cibles touchées.
func result() -> Vector2:
	return Vector2(play_time, 0.0) if won else Vector2(hits, 0.0)


func play(delta: float) -> void:
	left -= delta
	_flash -= delta
	var sub := tr("TRIAL_TARGETS") + "  ·  " + clock(left)
	screen("%d / %d" % [hits, targets.size()], SCREEN_GREEN if _flash > 0.0 else SCREEN_RED, WHITE, false, sub)
	if targets.is_empty() or left <= 0.0:
		end(targets.is_empty())


## Les cibles restent allumées jusqu'à la fin de l'écran de résultat.
func stop() -> void:
	shots.clear()
	set_physics_process(false)
	if w.player.vac.expelled.is_connected(_on_shot):
		w.player.vac.expelled.disconnect(_on_shot)
