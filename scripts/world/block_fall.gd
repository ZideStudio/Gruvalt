class_name BlockFall
extends Node
## Chutes de blocs d'un étage (grille : Blocks), nœud de l'étage : il se fige et disparaît avec lui. Largage depuis l'extracteur : dès l'alerte, le joueur est repoussé
## hors de la grille et n'y revient qu'une fois les blocs posés. Le bloc du dessus retombe d'une case quand on
## casse celui qui le porte, frappable pendant sa chute. Toute pépite prise sous un bloc qui tombe est chassée
## vers les murs.

const SETTLE := 0.32  # chute d'un bloc du dessus sur une case (s)
const PUSH := 7.0  # élan de l'expulsion hors de la grille (m/s)
const HOP := 3.0  # petit saut qui l'accompagne (m/s)
const BODY := 0.4  # rayon du joueur, marge comprise
const FLING := Vector2(22.0, 30.0)  # vitesse des pépites écrasées, filées vers les murs (m/s)
const FLING_UP := Vector2(4.0, 6.5)  # ... et vers le haut : en l'air jusqu'au mur ou presque
const SPREAD := 0.6  # écart à la direction qui part du centre de la grille (rad)

var b: Blocks
var guard_until := 0.0  # le joueur est tenu hors de la grille jusqu'à cet instant (s, horloge du moteur)


func _init(blocks: Blocks) -> void:
	b = blocks


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Les blocs (déjà construits à leur place) attendent cachés dans le caisson et tombent à l'ouverture des trappes.
func from_extractor(bodies: Array, cells: Array) -> void:
	var w := b.w
	w.extractor.spit()
	guard_until = _now() + Extractor.OPEN + Extractor.FALL + 0.1
	for body in bodies:
		var y: float = body.position.y
		body.position.y += Extractor.MOUTH_Y + 0.05
		body.create_tween().tween_property(body, "position:y", y, Extractor.FALL).set_delay(Extractor.OPEN) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	w._after(Extractor.OPEN + Extractor.FALL, _landed.bind(cells))


func _landed(cells: Array) -> void:
	var w := b.w
	var sm: StandardMaterial3D = b.shadow.material_override
	sm.albedo_color.a = 0.0
	if not w.elevator.riding:
		w.player.shake(0.6)
	w.sfx.at("land", w.level.to_global(Vector3.UP * 0.5), -6.0, 0.08)
	var fresh := []  # tous les blocs du largage : les pépites écrasées les traversent, pas les autres
	for i in cells:
		fresh.append_array(b.views[i].filter(func(v): return is_instance_valid(v)))
	for i in cells:
		var c := b.cell_center(i)
		var h := b.layers(i) * MineFloor.CELL
		w.dust(w.level.to_global(c + Vector3.UP * 0.1), Color(0.5, 0.5, 0.5))
		crush(c + Vector3.UP * h / 2, Vector3(0.5, h / 2, 0.5) * MineFloor.CELL, fresh)
		_eject(c, h)


## Le bloc du dessus de la cellule i (déjà rangé à la place du bloc cassé) retombe d'une case.
func settle(i: int, body: Node3D) -> void:
	var t := body.create_tween()
	t.tween_property(body, "position:y", body.position.y - MineFloor.CELL, SETTLE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_settled.bind(i, int(body.get_meta("sub"))))


## Posé à la hauteur s de sa pile (0 : au sol) : les pépites de sa nouvelle place sont écrasées.
func _settled(i: int, s: int) -> void:
	var w := b.w
	var c := b.cell_center(i) + Vector3.UP * s * MineFloor.CELL
	w.dust(w.level.to_global(c + Vector3.UP * 0.1), MineFloor.GREY)
	crush(c + Vector3.UP * 0.5 * MineFloor.CELL, Vector3.ONE * 0.5 * MineFloor.CELL, b.views[i].filter(func(v): return v != null))
	_eject(c, MineFloor.CELL)
	if w.player.global_position.distance_to(w.level.to_global(c)) < 4.0:
		w.player.shake(0.2)


## Pépites dans la boîte (centre en coordonnées de l'étage, demi-tailles) : écrasées, elles traversent tout un
## instant les blocs fresh (ceux qui viennent de tomber) et filent vers les murs, à l'opposé du centre de la grille
## (celui de la salle).
func crush(center: Vector3, half: Vector3, fresh: Array) -> void:
	var w := b.w
	var g := w.level.to_global(center)
	var mid := w.level.global_position
	for f in w.pool:
		if not f.active or f in w.player.held:
			continue
		var d := f.global_position - g
		if absf(d.x) < half.x + 0.05 and absf(d.y) < half.y + 0.05 and absf(d.z) < half.z + 0.05:
			var out := f.global_position - mid
			out.y = 0.0
			if out.length_squared() < 0.01:
				out = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
			out = out.normalized().rotated(Vector3.UP, randf_range(-SPREAD, SPREAD))
			f.fling(out * randf_range(FLING.x, FLING.y) + Vector3.UP * randf_range(FLING_UP.x, FLING_UP.y), fresh)


## Filet de sécurité : un joueur encore sous un bloc posé (colonne de hauteur h) est sorti par le bord le plus proche.
func _eject(c: Vector3, h: float) -> void:
	var w := b.w
	var p := w.level.to_local(w.player.global_position) - c
	var half := MineFloor.CELL / 2 + BODY
	if absf(p.x) >= half or absf(p.z) >= half or p.y >= h or p.y < -0.5:
		return
	var out := Vector3(signf(p.x) if p.x != 0.0 else 1.0, 0, 0) if absf(p.x) > absf(p.z) else Vector3(0, 0, signf(p.z) if p.z != 0.0 else 1.0)
	w.player.global_position += out * (half - absf(p.dot(out)) + 0.02)


## Pendant un largage, le joueur est chassé de la grille par un petit saut vers l'extérieur, et repoussé s'il essaie
## d'y revenir.
func _physics_process(delta: float) -> void:
	if _now() <= guard_until and not b.w.elevator.riding:
		repel(b.w, b.field.size * MineFloor.CELL / 2.0 + BODY, 3.0 * MineFloor.CELL, delta)


## Joueur dans le carré de demi-côté half centré sur la salle, sous la hauteur top : chassé par le bord le plus proche,
## d'un petit saut (largage, bloc du boss qui réapparaît).
static func repel(w: MineFloor, half: float, top: float, delta: float) -> void:
	var p := w.level.to_local(w.player.global_position)
	if absf(p.x) >= half or absf(p.z) >= half or p.y > top:
		return
	var out := Vector3(signf(p.x) if p.x != 0.0 else 1.0, 0, 0) if absf(p.x) > absf(p.z) else Vector3(0, 0, signf(p.z) if p.z != 0.0 else -1.0)
	w.player.global_position += out * minf(half - absf(p.dot(out)) + 0.02, PUSH * 1.5 * delta)
	if w.player.is_on_floor():
		w.player.velocity = out * PUSH + Vector3.UP * HOP
