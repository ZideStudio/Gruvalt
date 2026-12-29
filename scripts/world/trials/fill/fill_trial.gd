class_name FillTrial
extends RoomTrial
## « Remplissez l'ascenseur » : les pépites au sol et celles du joueur (mains, seau, inventaire) partent en poussière,
## et une dalle retombe de l'extracteur, de blocs de nubs pépites (trials.fill), en SLAB × SLAB cases au milieu de la
## grille ; leur nombre est à la mesure du joueur (FillLoad : chacun la sienne en épreuve commune) ; portes de l'ascenseur ouvertes (hors tension), plafond rallumé à
## moitié en orange, il faut en déposer une part (trials.fill : share) dans la cabine avant la fin du décompte (time).
## Part atteinte : le joueur est chassé de la cabine, la porte vitrée ne se ferme qu'une fois qu'il en est sorti (elle
## le bloquerait dedans), la cabine avale les pépites (CabinPurge), la porte se rouvre et c'est gagné.

const DOOR := 0.6  # fermeture, et réouverture, de la porte vitrée (s)
const CEILING := 0.5  # intensité des bandeaux du plafond, en orange, pendant l'épreuve
const CABIN_GLOW := 0.35  # lampe de la cabine, hors tension : assez pour voir dedans
const SILL := 0.62  # le joueur est chassé jusque-là (z du monde), au-delà du seuil de la cabine
const OUT_MAX := 1.2  # encore dedans passé ce temps (il lutte contre la poussée) : sorti d'un coup (s)
const SLAB := 3  # côté de la dalle (cases) : la plus petite grille des étages à épreuves

enum Stage { FILL, OUT, SHUT, PURGE, OPEN }

var total := 0  # pépites de la dalle
var need := 0
var left := 0.0
var stage := Stage.FILL
var _t := 0.0  # temps écoulé dans l'étape (s)
var _full := 0.0  # temps mis pour tout déposer (classement)
var _in := 0  # pépites déposées


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "fill"


func begin() -> void:
	venue.wipe()  # rien d'avance : toutes les pépites viennent de la dalle
	var count := FillLoad.new(w).blocks(value("time") * value("load"))
	total = w.blocks.reload(_slab(count), int(value("nubs")))
	need = ceili(total * value("share"))
	left = value("time")
	w.elevator.hold(true)
	w.elevator.glow = CABIN_GLOW
	lights.ceiling(ORANGE, CEILING)


## Piles de la dalle (cellule -> hauteur) : count blocs au milieu de la grille, couche par couche, cases tirées au hasard
## de l'épreuve, quelle que soit la taille de la grille.
func _slab(count: int) -> Dictionary:
	var n := w.blocks.field.size
	var k := mini(SLAB, n)
	var off := floori((n - k) / 2.0)
	var cells := []
	for r in k:
		for c in k:
			cells.append((off + r) * n + off + c)
	count = mini(count, cells.size() * Blocks.MAX_H)
	var heights := {}
	while count > 0:
		share.mix(cells)
		for i in cells.slice(0, mini(count, cells.size())):
			heights[i] = int(heights.get(i, 0)) + 1
		count -= cells.size()
	return heights


func play(delta: float) -> void:
	_t += delta
	match stage:
		Stage.FILL:
			left -= delta
			var n := w.elevator.purge.count()
			_in = n
			var sub := tr("TRIAL_NAME_FILL") + "  ·  " + clock(left)
			screen("%d / %d" % [mini(n, need), need], SCREEN_GREEN if n >= need else SCREEN_ORANGE, WHITE, false, sub)
			if n >= need:
				_full = value("time") - left
				_go(Stage.OUT)
			elif left <= 0.0:
				end(false)
		Stage.OUT:
			if not w.elevator._player_near():
				_go(Stage.SHUT)
				_glass(false)
			elif _t >= OUT_MAX:
				w.player.global_position.z = SILL
		Stage.SHUT:
			if _t >= DOOR + 0.2:
				_go(Stage.PURGE)
				w.elevator.purge.run()  # coroutine : busy jusqu'à la dernière pépite avalée
		Stage.PURGE:
			if not w.elevator.purge.busy:
				_go(Stage.OPEN)
				_glass(true)
		Stage.OPEN:
			if _t >= DOOR:
				end(true)


## Classement (TrialScore) : réussie, le temps pour déposer sa part ; ratée, le pourcentage déposé.
func result() -> Vector2:
	return Vector2(_full, 0.0) if won else Vector2(100.0 * _in / maxf(need, 1.0), 0.0)


func stop() -> void:
	w.elevator.glow = 0.0


## Console : la porte vitrée, fermée pour avaler les pépites, se rouvre.
func skip() -> void:
	if phase == Phase.PLAY and (stage == Stage.SHUT or stage == Stage.PURGE):
		_glass(true)
	super()


func _go(s: Stage) -> void:
	stage = s
	_t = 0.0


## Porte vitrée seule : la porte palière reste ouverte.
func _glass(open: bool) -> void:
	var e := w.elevator
	var tw := create_tween().set_parallel()
	for g in e.glass:
		tw.tween_property(g, "position:x", g.get_meta("open_x" if open else "closed_x"), DOOR)
	w.sfx.at("doors", e.cabin.global_position + Vector3(0, 1.2, Elevator.HALF.z), -12.0, 0.05)


## Avant que la porte vitrée ne se ferme, et tant qu'elle se ferme, le joueur est chassé de la cabine vers la salle,
## d'un petit saut (comme sous un largage de blocs : BlockFall). Finie en frénésie, de même : la suivante ferme l'ascenseur.
func _physics_process(delta: float) -> void:
	var chase := stage == Stage.OUT or stage == Stage.SHUT or (phase > Phase.PLAY and rush.y > 0)
	if not chase or not w.elevator._player_near():
		return
	var p := w.player
	p.global_position.z += minf(SILL - p.global_position.z, BlockFall.PUSH * 1.5 * delta)
	if p.is_on_floor():
		p.velocity = Vector3.BACK * BlockFall.PUSH + Vector3.UP * BlockFall.HOP
