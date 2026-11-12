class_name FillEvent
extends RoomEvent
## « Remplissez l'ascenseur » : les pépites au sol et celles du joueur (mains, seau, inventaire) partent en poussière,
## et une dalle complète retombe de l'extracteur ; portes de l'ascenseur ouvertes (hors tension), plafond rallumé à
## moitié en orange, il faut en déposer une part (events.fill : share) dans la cabine avant la fin du décompte (time).
## Part atteinte : la porte vitrée se ferme aussitôt en chassant le joueur, la cabine avale les pépites (CabinPurge),
## la porte se rouvre et c'est gagné.

const DOOR := 0.6  # fermeture, et réouverture, de la porte vitrée (s)
const CEILING := 0.5  # intensité des bandeaux du plafond, en orange, pendant l'épreuve
const PUFFS := 40  # nuages de poussière au plus, quand les pépites du sol disparaissent
const CABIN_GLOW := 0.35  # lampe de la cabine, hors tension : assez pour voir dedans

enum Stage { FILL, SHUT, PURGE, OPEN }

var total := 0  # pépites de la dalle
var need := 0
var left := 0.0
var stage := Stage.FILL
var _t := 0.0  # temps écoulé dans l'étape (s)


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "fill"


func begin() -> void:
	var puffs := 0
	for f in w.pool:
		if f.active:
			if puffs < PUFFS:
				w.dust(f.global_position, Economy.color(f.mat))
				puffs += 1
			f.deactivate()
	w.player.held.clear()
	GameState.inventory = {}  # rien d'avance : toutes les pépites viennent de la dalle
	GameState.bucket = {}
	GameState.items_changed.emit()
	total = w.blocks.reload()
	need = ceili(total * value("share"))
	left = value("time")
	w.elevator.hold(true)
	w.elevator.glow = CABIN_GLOW
	lights.ceiling(ORANGE, CEILING)


func play(delta: float) -> void:
	_t += delta
	match stage:
		Stage.FILL:
			left -= delta
			var n := w.elevator.purge.count()
			var sub := tr("EVENT_NAME_FILL") + "  ·  " + clock(left)
			screen("%d / %d" % [mini(n, need), need], SCREEN_GREEN if n >= need else SCREEN_ORANGE, WHITE, false, sub)
			if n >= need:
				_go(Stage.SHUT)
				_glass(false)
			elif left <= 0.0:
				end(false)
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


## Pendant que la porte vitrée se ferme, le joueur est chassé de la cabine vers la salle, d'un petit saut (comme sous
## un largage de blocs : BlockFall).
func _physics_process(delta: float) -> void:
	if stage != Stage.SHUT or not w.elevator._player_near():
		return
	var p := w.player
	p.global_position.z += minf(0.62 - p.global_position.z, BlockFall.PUSH * 1.5 * delta)
	if p.is_on_floor():
		p.velocity = Vector3.BACK * BlockFall.PUSH + Vector3.UP * BlockFall.HOP
