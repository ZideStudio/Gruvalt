class_name BlockFall
extends Node
## Chutes de blocs d'un étage (grille : Blocks), nœud de l'étage : il se fige et disparaît avec lui. Largage depuis l'extracteur : dès l'alerte, le joueur est repoussé
## hors de la grille et n'y revient qu'une fois les blocs posés. Le bloc du dessus retombe d'une case quand on
## casse celui qui le porte, frappable pendant sa chute. Toute pépite prise sous un bloc qui tombe est écrasée.

const SETTLE := 0.32  # chute d'un bloc du dessus sur une case (s)
const PUSH := 7.0  # élan de l'expulsion hors de la grille (m/s)
const HOP := 3.0  # petit saut qui l'accompagne (m/s)
const BODY := 0.4  # rayon du joueur, marge comprise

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
	for i in cells:
		var c := b.cell_center(i)
		var h := b.layers(i) * MineFloor.CELL
		w.dust(w.level.to_global(c + Vector3.UP * 0.1), Color(0.5, 0.5, 0.5))
		crush(c + Vector3.UP * h / 2, Vector3(0.5, h / 2, 0.5) * MineFloor.CELL)
		_eject(c, h)


## Le bloc du dessus de la cellule i (déjà rangé à la place du bloc cassé) retombe d'une case.
func settle(i: int, body: Node3D) -> void:
	var t := body.create_tween()
	t.tween_property(body, "position:y", body.position.y - MineFloor.CELL, SETTLE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(_settled.bind(i))


func _settled(i: int) -> void:
	var w := b.w
	var c := b.cell_center(i)
	w.dust(w.level.to_global(c + Vector3.UP * 0.1), MineFloor.GREY)
	crush(c + Vector3.UP * 0.5 * MineFloor.CELL, Vector3.ONE * 0.5 * MineFloor.CELL)
	_eject(c, MineFloor.CELL)
	if w.player.global_position.distance_to(w.level.to_global(c)) < 4.0:
		w.player.shake(0.2)


## Pépites dans la boîte (centre en coordonnées de l'étage, demi-tailles) : écrasées, en poussière.
func crush(center: Vector3, half: Vector3) -> void:
	var w := b.w
	var g := w.level.to_global(center)
	for f in w.pool:
		if not f.active or f in w.player.held:
			continue
		var d := f.global_position - g
		if absf(d.x) < half.x + 0.05 and absf(d.y) < half.y + 0.05 and absf(d.z) < half.z + 0.05:
			w.dust(f.global_position, Economy.color(f.mat))
			f.deactivate()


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
	var w := b.w
	if _now() > guard_until or w.elevator.riding:
		return
	var p := w.level.to_local(w.player.global_position)
	var half := b.field.size * MineFloor.CELL / 2.0 + BODY
	if absf(p.x) >= half or absf(p.z) >= half or p.y > 3.0 * MineFloor.CELL:
		return
	var out := Vector3(signf(p.x) if p.x != 0.0 else 1.0, 0, 0) if absf(p.x) > absf(p.z) else Vector3(0, 0, signf(p.z) if p.z != 0.0 else -1.0)
	w.player.global_position += out * minf(half - absf(p.dot(out)) + 0.02, PUSH * 1.5 * delta)
	if w.player.is_on_floor():
		w.player.velocity = out * PUSH + Vector3.UP * HOP
