class_name SortRing
extends TrialPeers
## Tri en rond (épreuve commune) : les participants au même niveau, chacun à son poste, en rond autour du milieu de la
## salle. Chacun se voit au premier poste, face au grand écran : le rond tourne pour lui (deux : face à face ; trois : un
## en face à gauche, un en face à droite…). Au-delà de trials.sort.ring joueurs, plusieurs ronds équilibrés (rang % k).
## Rond figé au début du jeu (form) : nous, les lignes du classement vues à leurs poses au même niveau (TrialRanking,
## sans les faux participants), l'hologramme de test ; triés par identifiant : le même ordre chez tous. Les postes des
## autres sont réels (SortStation remote), leurs appuis (Pose.poke) y sont rejoués (même file : même graine, même
## niveau) ; leurs hologrammes, ancrés à leur poste (anchor : rotation de leur place autour du milieu), appuient de la
## main gauche (vert) ou droite (rouge) ; une erreur (bouton reçu contre la file) y fait attendre le tapis et clignoter
## la lampe en rouge, comme chez lui. Hors de notre rond, on ne les voit pas pendant le jeu (sees).
## Fin (settle, dans le noir) : chacun est replacé au repère commun, le même chez tous (angles : sa place du rond sans
## la rotation qui le mettait au premier poste ; ronds et niveaux entrelacés), sa pose le dit (Pose.settled) ; au
## classement, chacun est là où il est vraiment pour les autres.

const R_MIN := 3.5  # rayon du rond à deux (m)
const WIDE := 4.6  # place d'un poste le long du rond, écart compris (m)
const FRONT := 1.2  # du centre d'un poste à son bord côté milieu (le brasero) (m)
const COUNT := 16  # compteur d'appuis de Pose.poke (4 bits, puis le dernier bouton)
const LEVELS := 3  # niveaux de l'épreuve : leurs ronds s'entrelacent au repère commun
const SWAY := Vector2(0.015, 0.04)  # écarts d'un poste, presque droit : rad, m

var trial: SortTrial
var ids: Array[int] = []  ## notre rond, dans l'ordre (lignes de TrialRanking : SELF, TEST, identifiants)
var me := 0  ## notre rang dans ids
var radius := 0.0
var formed := false
var stations := {}  ## id -> SortStation d'un autre
var presses := 0  ## nos tris (Pose.poke)
var last := 0  ## notre dernier bouton (0 : vert, 1 : rouge)
var angles := {}  ## id -> angle de sa place au repère commun (tous les ronds, tous les niveaux vus)
var done := false  ## replacés au repère commun (settle)
var _heard := {}  ## id -> son compteur d'appuis reçu
var _sorted := {}  ## id -> pépites triées à son poste


func _init(t: SortTrial) -> void:
	trial = t


## Le rond, au début du jeu : qui en est, notre rang, le rayon ; les angles de tous au repère commun.
func form() -> void:
	var r := trial.ranking
	for lvl in range(1, LEVELS + 1):
		var all: Array[int] = []
		if lvl == trial.level:
			all.append(TrialRanking.SELF)
		if r:
			for id: int in r.rows:
				if id != TrialRanking.SELF and not r.rows[id].gone and not r.is_bot(id) and r.level_of(id) == lvl:
					all.append(id)
		if not all.is_empty():
			_seat(all, lvl)
	var n := ids.size()
	me = ids.find(TrialRanking.SELF)
	radius = 0.0 if n <= 1 else maxf(R_MIN, WIDE / (2.0 * sin(PI / n)) + FRONT)
	formed = true


## Les membres d'un niveau, en k ronds équilibrés (rang % k) : leurs angles au repère commun, les ronds et les niveaux
## décalés d'une fraction de place (on ne s'y superpose pas) ; le nôtre retenu (ids). Seul dans son rond : au milieu.
func _seat(all: Array[int], lvl: int) -> void:
	all.sort_custom(func(a: int, b: int) -> bool: return _key(a) < _key(b))
	var k := ceili(all.size() / maxf(trial.value("ring"), 1.0))
	for j in k:
		var ring: Array[int] = []
		for i in range(j, all.size(), k):
			ring.append(all[i])
		var n := ring.size()
		var f := float(LEVELS * j + lvl - 1) / (LEVELS * k)
		for i in n:
			angles[ring[i]] = 0.0 if n <= 1 else TAU * (i + f) / n
		if TrialRanking.SELF in ring:
			ids = ring


## Repère du poste de id (coordonnées de l'étage) : sa place dans le rond, poussé du milieu de radius, ses petits
## écarts tirés de son identifiant (les mêmes chez lui, où il est au premier poste).
func place(id: int) -> Transform3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_key(TrialRanking.SELF if id == TrialRanking.TEST else id))  # le test imite nos poses
	var sway := Transform3D(Basis(Vector3.UP, rng.randf_range(-SWAY.x, SWAY.x)), Vector3(rng.randf_range(-SWAY.y, SWAY.y), 0.0, 0.0))
	return anchor(id) * Transform3D(Basis(), Vector3(0.0, 0.0, -radius)) * sway


## Postes des autres membres du rond, la file au départ.
func build(queue: Array[String]) -> void:
	for id in ids:
		if id == TrialRanking.SELF:
			continue
		var s := SortStation.new()
		s.transform = place(id)
		trial.add_child(s)
		s.build(trial.w, Callable(), Callable(), true)
		s.fill(queue.slice(0, SortStation.SLOTS))
		stations[id] = s
		_heard[id] = 0
		_sorted[id] = 0


## Nous venons de trier (bouton rouge : burn).
func pressed(burn: bool) -> void:
	presses += 1
	last = int(burn)


func poke() -> int:
	return presses % COUNT | last << 4


func settled() -> bool:
	return done


## Fin, dans le noir : nous passons au repère commun ; l'angle dont tourner le joueur autour du milieu.
func settle() -> float:
	if done or not formed:
		return 0.0
	done = true
	return angles.get(TrialRanking.SELF, 0.0)


## Rotation qui met la pose de id dans notre repère : au jeu, sa place du rond (nous au premier poste) ; replacé
## (settled) ou nous, d'après le repère commun. L'hologramme de test imite nos poses : toujours sa place du rond.
func anchor(id: int, settled := false) -> Transform3D:
	if not formed:
		return Transform3D.IDENTITY
	var mine: float = 0.0 if done else angles.get(TrialRanking.SELF, 0.0)
	var a: float = angles.get(id, 0.0) - angles.get(TrialRanking.SELF, 0.0) if id == TrialRanking.TEST \
		else (0.0 if settled or not angles.has(id) else angles[id]) - mine
	return Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)


## Pendant le jeu, seulement ceux de notre rond ; ensuite, tous (classement).
func sees(id: int) -> bool:
	return not formed or trial.phase > RoomTrial.Phase.PLAY or id in ids


## Pose de id (son compteur d'appuis) : ses tris manqués rejoués à son poste, puis le dernier, sa main au bouton. Un
## appui perdu par le réseau est comblé par le bon choix ; le dernier suit le bouton reçu.
func hear(id: int, poke_bits: int) -> void:
	var s: SortStation = stations.get(id)
	if s == null or not is_instance_valid(s):
		return
	var c := poke_bits & (COUNT - 1)
	var steps := (c - int(_heard[id]) + COUNT) % COUNT
	_heard[id] = c
	var q := trial.queue
	for i in steps:
		var k: int = _sorted[id]
		if k >= q.size():
			return
		var burn := (poke_bits >> 4) & 1 == 1 if i == steps - 1 else q[k] == SortTrial.BAD
		_sorted[id] = k + 1
		var nxt := q[k + SortStation.SLOTS] if k + SortStation.SLOTS < q.size() else ""
		var wait := 0.0 if (q[k] == SortTrial.BAD) == burn else trial.miss_wait()
		if burn:
			s.burn(nxt, wait)
		else:
			s.keep(nxt, wait)
		if i == steps - 1:
			s.sink(int(burn))
			var h := trial.w.holos.of(id)
			if h:
				h.press(s.buttons[int(burn)].global_position, int(burn))


## Fin : les postes des autres disparaissent avec le nôtre (dans le noir de la fin).
func clear() -> void:
	for s: SortStation in stations.values():
		if is_instance_valid(s):
			s.queue_free()
	stations.clear()


## Clé d'ordre, la même chez tous : l'identifiant de membre (nous : le nôtre ; seul, -1 ; le test toujours d'abord).
func _key(id: int) -> int:
	if id == TrialRanking.TEST:
		return -2
	if id == TrialRanking.SELF:
		return Net.me() if Net.in_group() else -1
	return id
