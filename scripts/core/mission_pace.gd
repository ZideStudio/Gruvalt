class_name MissionPace
extends RefCounted
## Rythme des missions chronométrées (« N blocs en 60 s ») : ce qui s'est fait dans la dernière fenêtre de chacune (balance.json,
## missions.goals.<genre>.time s), à l'horloge du jeu, arrêtée en pause. Rien n'est sauvegardé : la mission garde le meilleur
## essai.

const OF := {"break": "rush", "sell": "burst"}  # ce qui se passe en jeu -> genre de mission
const KINDS := ["rush", "burst"]

static var clock := 0.0  # temps de jeu (s), avancé par MineFloor
static var _log := {}  # genre -> [[instant, quantité]…], du plus ancien au plus récent
static var _sum := {}  # genre -> total de la fenêtre


static func reset() -> void:
	_log = {}
	_sum = {}


## what vient de se produire n fois : total de sa fenêtre.
static func add(what: String, n: float) -> float:
	var kind: String = OF[what]
	var all: Array = _log.get_or_add(kind, [])
	all.append([clock, n])
	_sum[kind] = float(_sum.get(kind, 0.0)) + n
	var since := clock - float(Missions.cfg().goals[kind].time)
	while all[0][0] < since:
		_sum[kind] -= all.pop_front()[1]
	return _sum[kind]
