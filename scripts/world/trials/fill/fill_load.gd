class_name FillLoad
extends RefCounted
## Quantité de « Remplissez l'ascenseur » (FillTrial), à la mesure du joueur : le plus grand nombre de blocs qu'il peut
## casser, ramasser et porter à la cabine dans la part `load` du décompte (la difficulté), d'après sa pioche, son
## meilleur outil (mains, seau, aspistolet) et les minerais de l'étage. Entre blocks_min et blocks_max. Joueur moyen :
## trials.fill.pace, les mêmes estimations que tools/balance_sim.py (_flow).

var w: MineFloor
var pace: Dictionary
var nubs := 0
var share := 0.0
var _mine := 0.0  # casser un bloc (s)
var _tools := []  # par outil possédé : [pépites par voyage, voyage (s), ramasser et déposer une pépite (s)]


func _init(world: MineFloor) -> void:
	w = world
	var c: Dictionary = Economy.data.trials.fill
	pace = c.pace
	nubs = int(c.nubs)
	share = float(c.share)
	_mine = _hits() * w.player.swing_cooldown() + float(pace.aim)
	_hands()
	if GameState.level("bucket") > 0:
		_bucket()
	if GameState.level("vacuum") > 0:
		_vacuum()


## Blocs de la dalle, pour en occuper le joueur pendant room secondes.
func blocks(room: float) -> int:
	var c: Dictionary = Economy.data.trials.fill
	var n := int(c.blocks_min)
	while n < int(c.blocks_max) and time(n + 1) <= room:
		n += 1
	return n


## Temps estimé pour déposer la part demandée d'une dalle de n blocs (s) ; il ne revient pas du dernier voyage.
func time(n: int) -> float:
	var bits := ceili(n * nubs * share)
	var best := INF
	for t in _tools:
		best = minf(best, (ceili(bits / float(t[0])) - 0.5) * t[1] + bits * t[2])
	return ceili(bits / float(nubs)) * _mine + best


## Coups par bloc, en moyenne, aux minerais que porte la dalle (Blocks.spec).
func _hits() -> float:
	var ores: Dictionary = Economy.floor_spec(w.blocks.spec).ores
	var sum := 0.0
	var total := 0.0
	for m in ores:
		sum += float(ores[m]) * Economy.hits_needed(m, GameState.pickaxe)
		total += float(ores[m])
	return sum / maxf(total, 0.001)


## Aller et retour entre la grille et la cabine, déposé d'à reach mètres (s).
func _walk(reach: float) -> float:
	return 2.0 * maxf(MineFloor.ROOM_HALF - reach, 0.0) / float(pace.walk)


func _hands() -> void:
	var each := float(pace.pick) * (1.0 - GameState.value("grab_assist"))
	_tools.append([maxi(int(GameState.value("grab")), 1), _walk(float(pace.hand_reach)) + float(pace.hand_throw), each])


func _bucket() -> void:
	var pile := int(float(pace.pile) * PI * pow(GameState.value("bucket_reach"), 2.0))  # pépites sous un coup d'écope
	var per := maxi(mini(int(GameState.value("bucket_grab")), pile), 1)
	var each := (float(Economy.data.bucket_scoop) + float(pace.scoop_aim)) / per + 1.0 / GameState.value("bucket_pour")
	_tools.append([maxi(GameState.bucket_capacity(), 1), _walk(1.5) + float(pace.settle), each])


func _vacuum() -> void:
	var places := maxi(GameState.bag_capacity(), 1)
	var empty := 0.0  # vider un sac plein : la cadence d'expulsion monte (Player.send_gap)
	for i in places:
		empty += w.player.send_gap(empty)
	var room := places * GameState.fuse()  # une place fusionnée sort d'un seul tir
	var each := 1.0 / (float(pace.suck) * GameState.value("range") * GameState.value("suction")) + empty / room
	_tools.append([room, _walk(GameState.value("throw_range") * float(pace.shot)) + float(pace.settle), each])
