class_name BlockFall
extends Node
## Chutes de blocs d'un étage (grille : Blocks), nœud de l'étage : il se fige et disparaît avec lui. Largage depuis l'extracteur : on peut rester sous les
## blocs jusqu'au dernier moment ; celui qui arrive sur la tête du joueur le file contre les murs, comme les pépites. Le bloc du dessus retombe d'une case quand on
## casse celui qui le porte, frappable pendant sa chute. Toute pépite prise sous un bloc qui tombe est chassée
## vers les murs.

const SETTLE := 0.32  # chute d'un bloc du dessus sur une case (s)
const PUSH := 7.0  # élan de l'expulsion hors de la grille (m/s)
const HOP := 3.0  # petit saut qui l'accompagne (m/s)
const BODY := 0.4  # rayon du joueur, marge comprise
const HEAD := 2.4  # dessous d'un bloc qui tombe plus bas que les pieds + HEAD : il touche le joueur (marge : il va vite)
const BLOW := Vector2(30.0, 6.0)  # joueur pris sous un bloc : vitesse vers les murs, puis vers le haut (m/s) : en l'air jusqu'au mur
const STRIKE := Vector2(1.7, 0.6)  # tremblement au contact : force (au-delà de 1 : choc violent), durée (s)
const FLING := Vector2(22.0, 30.0)  # vitesse des pépites écrasées, filées vers les murs (m/s)
const FLING_UP := Vector2(4.0, 6.5)  # ... et vers le haut : en l'air jusqu'au mur ou presque
const SPREAD := 0.6  # écart à la direction qui part du centre de la grille (rad)

var b: Blocks
var guard_until := 0.0  # fin du largage en cours (s, horloge du moteur)
var _falling := []  # blocs du largage en cours
var _out := Vector3.ZERO  # touché par un bloc : direction où il file, jusqu'à être sorti de la grille (nulle : pas touché)


func _init(blocks: Blocks) -> void:
	b = blocks
	set_physics_process(false)


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Les blocs (déjà construits à leur place) attendent cachés dans le caisson et tombent à l'ouverture des trappes.
func from_extractor(bodies: Array, cells: Array) -> void:
	var w := b.w
	w.extractor.spit(w.items.follow() if is_instance_valid(w.items) else 0.0)  # les outils perdus suivent les blocs
	guard_until = _now() + Extractor.OPEN + Extractor.FALL + 0.1
	if b.w.bonuses.on("pour"):  # case par case, d'autres blocs tombent encore
		_falling = _falling.filter(func(x) -> bool: return is_instance_valid(x)) + bodies
	else:
		_falling = bodies
		_out = Vector3.ZERO
	set_physics_process(true)
	for body in bodies:
		airborne(body, 1)
		var y: float = body.position.y
		body.position.y += Extractor.MOUTH_Y + 0.05
		body.create_tween().tween_property(body, "position:y", y, Extractor.FALL).set_delay(Extractor.OPEN) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	w._after(Extractor.OPEN + Extractor.FALL, _landed.bind(cells, bodies))


func _landed(cells: Array, bodies: Array) -> void:
	var w := b.w
	var sm: StandardMaterial3D = b.shadow.material_override
	sm.albedo_color.a = 0.0
	if not w.elevator.riding:
		w.player.shake(0.6 if cells.size() > 4 else 0.15)
	w.sfx.at("land", w.level.to_global(Vector3.UP * 0.5), -6.0, 0.08)
	var fresh := []  # tous les blocs du largage : les outils écrasés les traversent, pas les autres
	for i in cells:
		fresh.append_array(b.views[i].filter(func(v): return is_instance_valid(v)))
	for i in cells:
		var c := b.cell_center(i)
		var h: float = b.views[i].size() * MineFloor.CELL
		w.dust(w.level.to_global(c + Vector3.UP * 0.1), Color(0.5, 0.5, 0.5))
		crush(c + Vector3.UP * h / 2, Vector3(0.5, h / 2, 0.5) * MineFloor.CELL, fresh, true)
		_eject(c, h)
	for body in bodies:
		airborne(body, -1)
	b.blend()
	if w.rival.is_empty() and cells.any(func(i): return b.field.cells[i].any(func(x): return x != null and x.mat == "copper")):
		InfoTips.copper(w)


## Le bloc du dessus de la cellule i (déjà rangé à la place du bloc cassé) retombe d'une case.
func settle(i: int, body: Node3D) -> void:
	airborne(body, 1)
	var t := body.create_tween()
	t.tween_property(body, "position:y", body.position.y - MineFloor.CELL, SETTLE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_settled.bind(i, int(body.get_meta("sub")), body))


## Posé à la hauteur s de sa pile (0 : au sol) : les pépites de sa nouvelle place sont écrasées.
func _settled(i: int, s: int, body: Node3D) -> void:
	var w := b.w
	var c := b.cell_center(i) + Vector3.UP * s * MineFloor.CELL
	w.dust(w.level.to_global(c + Vector3.UP * 0.1), MineFloor.GREY)
	var col: Array = b.views[i].filter(func(v): return is_instance_valid(v))
	# le bas de sa nouvelle place seulement : celles qui le suivaient, posées dessus, ne sont pas écrasées
	crush(c + Vector3.UP * 0.3 * MineFloor.CELL, Vector3(0.5, 0.3, 0.5) * MineFloor.CELL, col)
	_eject(c, MineFloor.CELL)
	if w.player.global_position.distance_to(w.level.to_global(c)) < 4.0:
		w.player.shake(0.2)
	airborne(body, -1)
	b.blend(i)
	b.wake(i)  # endormies sur la pile pendant sa chute


## Pépites endormies dans la colonne de centre c (globale, au sol), de demi-largeurs half (x, z) : réveillées.
static func wake(w: MineFloor, c: Vector3, half: Vector3) -> void:
	for f in w.frags.in_box(c, Vector3(half.x, MineFloor.HEIGHT, half.z), Basis(), 8192):
		if f.sleeping and absf(f.global_position.x - c.x) < half.x and absf(f.global_position.z - c.z) < half.z:
			f.sleeping = false


## Bloc qui tombe (n = 1) ou se pose (n = -1) : ses franges attendent qu'il soit posé (RockFringes).
static func airborne(body, n: int) -> void:
	if is_instance_valid(body):
		body.set_meta("airborne", int(body.get_meta("airborne", 0)) + n)


## Pépites dans la boîte (centre en coordonnées de l'étage, demi-tailles) : écrasées, elles filent vers les murs, à
## l'opposé du centre de la grille (celui de la salle), au travers des blocs fresh (ceux qui viennent de tomber, un
## instant). lift (dalle entière) : elles ressortent plutôt au haut de la boîte, sans exception de collision : des
## milliers à la fois restent légères. Les Roombots dessous sont éjectés, les outils projetés comme elles.
func crush(center: Vector3, half: Vector3, fresh: Array, lift := false) -> void:
	var w := b.w
	var g := w.level.to_global(center)
	var mid := w.level.global_position
	var up := w.level.to_global(center + Vector3.UP * half.y).y + Fragment.SIZE
	for f in w.frags.in_box(g, half + Vector3.ONE * 0.05, Basis(), 4096):
		if f in w.player.held:
			continue
		var d := f.global_position - g
		if absf(d.x) < half.x + 0.05 and absf(d.y) < half.y + 0.05 and absf(d.z) < half.z + 0.05:
			var out := f.global_position - mid
			out.y = 0.0
			if out.length_squared() < 0.01:
				out = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
			out = out.normalized().rotated(Vector3.UP, randf_range(-SPREAD, SPREAD))
			if lift:
				f.global_position.y = up + randf() * 0.3
			f.fling(out * randf_range(FLING.x, FLING.y) + Vector3.UP * randf_range(FLING_UP.x, FLING_UP.y), [] if lift else fresh)
	if is_instance_valid(w.roombots):  # un Roombot dessous est éjecté
		w.roombots.crush(g, half)
	if is_instance_valid(w.items):  # un outil aussi, comme les pépites
		w.items.crush(g, half, fresh, func(at: Vector3) -> Vector3:
			var out := at - mid
			out.y = 0.0
			if out.length_squared() < 0.01:
				out = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
			out = out.normalized().rotated(Vector3.UP, randf_range(-SPREAD, SPREAD))
			return out * randf_range(FLING.x, FLING.y) * 0.5 + Vector3.UP * randf_range(FLING_UP.x, FLING_UP.y))


## Filet de sécurité : un joueur encore sous un bloc posé (colonne de hauteur h) est sorti par le bord le plus proche.
func _eject(c: Vector3, h: float) -> void:
	var w := b.w
	var p := w.level.to_local(w.player.global_position) - c
	var half := MineFloor.CELL / 2 + BODY
	if absf(p.x) >= half or absf(p.z) >= half or p.y >= h or p.y < -0.5:
		return
	var out := Vector3(signf(p.x) if p.x != 0.0 else 1.0, 0, 0) if absf(p.x) > absf(p.z) else Vector3(0, 0, signf(p.z) if p.z != 0.0 else 1.0)
	w.player.global_position += out * (half - absf(p.dot(out)) + 0.02)


## Pendant un largage, le joueur n'est chassé qu'au contact d'un bloc : filé hors de la grille, jusqu'aux murs.
func _physics_process(delta: float) -> void:
	var w := b.w
	var falling := _now() <= guard_until
	if not falling and _out == Vector3.ZERO:
		set_physics_process(false)
		return
	if w.elevator.riding:
		_out = Vector3.ZERO
		return
	if falling and _out == Vector3.ZERO and _hit():
		_out = strike(w)
	if _out != Vector3.ZERO and not blast(w, b.field.size * MineFloor.CELL / 2.0 + BODY, _out, delta):
		_out = Vector3.ZERO


## Un bloc du largage arrive sur le joueur : au-dessus de lui, son dessous déjà à hauteur de tête.
func _hit() -> bool:
	var p := b.w.level.to_local(b.w.player.global_position)
	var reach := MineFloor.CELL / 2 + BODY
	for body in _falling:
		if not is_instance_valid(body):
			continue
		var c: Vector3 = body.position
		if absf(c.x - p.x) < reach and absf(c.z - p.z) < reach and reaches(b.w, c.y - MineFloor.CELL / 2) \
				and c.y + MineFloor.CELL / 2 > p.y:
			return true
	return false


## Le dessous d'un bloc qui tombe (hauteur dans l'étage) est assez bas pour toucher la tête du joueur.
static func reaches(w: MineFloor, bottom: float) -> bool:
	return bottom < w.level.to_local(w.player.global_position).y + HEAD


## Un bloc (ou le boss) touche le joueur : écran secoué ; rend la direction où il file, à l'opposé du centre de la salle.
static func strike(w: MineFloor) -> Vector3:
	w.player.shake(STRIKE.x, STRIKE.y)
	w.sfx.at("whoosh", w.player.global_position)
	var out := w.level.to_local(w.player.global_position)
	out.y = 0.0
	if out.length_squared() < 0.01:
		out = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	return out.normalized().rotated(Vector3.UP, randf_range(-SPREAD, SPREAD))


## Joueur touché (strike) dans le carré de demi-côté half centré sur la salle : sorti dans la direction out, au travers
## des blocs, à la vitesse speed.x ; au bord, il garde cet élan jusqu'aux murs (PlayerMovement.hurl). Vrai tant qu'il y est.
static func blast(w: MineFloor, half: float, out: Vector3, delta: float, speed := BLOW) -> bool:
	var p := w.level.to_local(w.player.global_position)
	var left := INF  # distance au bord, le long de out
	for k in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		if absf(p[k]) >= half:
			left = 0.0
		elif absf(out[k]) > 0.01:
			left = minf(left, (half + 0.02 - p[k] * signf(out[k])) / absf(out[k]))
	var step := speed.x * delta
	w.player.global_position += out * minf(left, step)
	if left > step:
		w.player.velocity = Vector3.ZERO  # porté : ni chute ni marche au travers des blocs
		return true
	w.player.motion.hurl(w.player, out * speed.x + Vector3.UP * speed.y)
	return false


## Joueur dans le carré de demi-côté half centré sur la salle, sous la hauteur top : chassé par le bord le plus proche
## (à rate m/s), d'un petit saut (le piano d'Écho qui lui tombe dessus). Vrai s'il y était encore.
static func repel(w: MineFloor, half: float, top: float, delta: float, rate := PUSH * 1.5) -> bool:
	var p := w.level.to_local(w.player.global_position)
	if absf(p.x) >= half or absf(p.z) >= half or p.y > top:
		return false
	var out := Vector3(signf(p.x) if p.x != 0.0 else 1.0, 0, 0) if absf(p.x) > absf(p.z) else Vector3(0, 0, signf(p.z) if p.z != 0.0 else -1.0)
	w.player.global_position += out * minf(half - absf(p.dot(out)) + 0.02, rate * delta)
	if w.player.is_on_floor():
		w.player.velocity = out * PUSH + Vector3.UP * HOP
	return true
