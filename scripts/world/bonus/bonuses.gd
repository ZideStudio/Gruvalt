class_name Bonuses
extends Node
## Bonus de la salle (dès le -23 de la phase 2 ; réglages : balance.json « bonuses ») : un bloc bonus (BonusBlock)
## tombe parfois avec la dalle ; cassé, ses étoiles tournent autour du joueur (BonusStars), puis son effet part, un seul à la
## fois. Le tirage suit le temps passé sans bonus ; le tout premier est garanti dès la première dalle, bien en vue. Chaque
## effet se lit là où il agit (on, mult) ; ici : tirage, durée, pause pendant une épreuve commune, fin. Rien n'est
## sauvegardé, sauf le premier bonus cassé (carnet, FIRST) et les effets déjà vus (« bonus:<id> », fiches des Archives).
## Affichage : BoardBonus, ArBonus ; salle et sons : BonusShow.

const IDS := ["frenzy", "haste", "sale", "sweep", "pour", "vacuum", "column", "vein"]
const FIRST := "bonus:first"  # carnet : premier bloc bonus cassé
const COLOR := Color(0.65, 0.3, 1.0)  # la couleur des bonus, qu'aucun minerai n'a : pépites, croix au sol, écrans
const NONE := Vector2i(-1, -1)
const COUNT_GAP := 0.25  # intervalle entre deux comptes des blocs du filon (s)

var w: MineFloor
var id := ""  # bonus en cours ("" : aucun)
var left := 0.0  # temps restant (s) ; Filon : blocs restants
var span := 1.0  # left au départ
var idle := 0.0  # temps passé sans bonus là où il pourrait y en avoir (s)
var last := ""  # le dernier : il ne revient pas tout de suite
var due := false  # un bloc bonus tombera à la prochaine dalle (le précédent perdu : épreuve, ascenseur ; console)
var show := BonusShow.new(self)
var vein := BonusVein.new()
var _stars: BonusStars  # étoiles du bloc cassé, en vol : le bonus part à leur arrivée
var _teach := false  # premier bonus du joueur : les cartes d'information attendent sa fin, la sienne passera devant
var _block: Node3D  # bloc bonus de la grille, pas encore cassé
var _held := false  # en pause à l'image d'avant
var _column_at := 0.0  # dernière colonne brisée (s, horloge du moteur)
var _count := 0.0
var _since := 0  # départ de l'effet (ms) et ventes d'alors : durée et gain, pour les logs d'analyse
var _earned := 0.0


func _init(world: MineFloor) -> void:
	w = world


func _ready() -> void:
	add_child(BonusSweep.new(self))


static func cfg(kind: String) -> Dictionary:
	return Economy.base.bonuses[kind]


static func title(kind: String) -> String:
	return "BONUS_" + kind.to_upper()


## L'effet kind agit en ce moment.
func on(kind: String) -> bool:
	return id == kind and not halted()


## Force d'un effet (balance.json, power), 1 tant qu'il n'agit pas.
func mult(kind: String) -> float:
	return float(cfg(kind).power) if on(kind) else 1.0


func running() -> bool:
	return not id.is_empty()


## Un bonus en cours, ou ses étoiles encore en vol.
func busy() -> bool:
	return running() or flying()


func flying() -> bool:
	return is_instance_valid(_stars)


## Une épreuve se joue : tout s'arrête, le bonus reprend à sa fin.
func halted() -> bool:
	return is_instance_valid(w.trials.current) and w.trials.current.phase != RoomTrial.Phase.DONE


## Brise-colonne : ce coup-ci en brise une (une toutes les « every » s au plus : pépites plafonnées).
func column() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if not on("column") or now - _column_at < float(cfg("column").every):
		return false
	_column_at = now
	return true


## Extracteur ouvert : le joueur est trop près de la case i pour qu'un bloc y tombe (il serait projeté sans arrêt).
func crowded(i: int) -> bool:
	var to := w.level.to_local(w.player.global_position) - w.blocks.cell_center(i)
	return Vector2(to.x, to.z).length() < float(cfg("pour").away)


## Décompte affiché : minutes et secondes, ou blocs restants du filon.
func clock() -> String:
	var n := ceili(left)
	if id == "vein":
		return "×%d" % n
	return "%d:%02d" % [floori(n / 60.0), n % 60] if n >= 60 else "%d s" % n


## Largage d'une dalle : place du bloc bonus (cellule, couche), NONE s'il n'y en a pas.
func choose(b: Blocks) -> Vector2i:
	if busy() or halted() or not _open() or Economy.is_boss(w.level_floor):
		return NONE
	if _first():
		return BonusBlock.front(b)
	if not due and randf() >= _chance():
		return NONE
	return BonusBlock.anywhere(b)


## Le bloc choisi (choose), en train de tomber.
func place(body: Node3D) -> void:
	due = false
	_block = body
	BonusBlock.dress(w, body)
	Telemetry.note("bonus", {"do": "block"})


## Grille effondrée par une épreuve : son bloc bonus pas encore cassé reviendra à la dalle suivante.
func lost() -> void:
	if is_instance_valid(_block):
		due = not _first()  # le premier revient de lui-même
		Telemetry.note("bonus", {"do": "lost"})
	_block = null


## Bloc bonus cassé (Blocks._break, une fois la grille à jour) : ses étoiles vont au joueur, puis le bonus part (arrived).
func broken(stars: Array[Transform3D]) -> void:
	_block = null
	_drop_stars()
	_stars = BonusStars.new(self, stars)
	add_child(_stars)
	w.player.auto.suspend()


## Les étoiles se sont envolées : tirage et départ.
func arrived() -> void:
	_stars = null
	var kind: String = Economy.base.bonuses.first if _first() else _pick()
	GameState.journal.found[FIRST] = true
	start(kind)


## Étoiles interrompues ; back : le bloc bonus reviendra (le premier revient de lui-même).
func _drop_stars(back := false) -> void:
	if not is_instance_valid(_stars):
		return
	_stars.queue_free()
	_stars = null
	due = back and not _first()


## k : durée multipliée (offert par une mission globale : Missions.claim).
func start(kind: String, k := 1.0) -> void:
	stop()
	id = kind
	last = kind
	GameState.journal.find("bonus:" + kind)
	left = float(cfg(kind).get("time", 0.0)) * k
	if kind == "vein":
		left = vein.begin(w, k)
	span = maxf(left, 1.0)
	_since = Time.get_ticks_msec()
	_earned = GameState.journal.totals.get("earn", 0.0)
	Telemetry.note("bonus", {"do": "start", "id": id, "x": k})
	_held = false
	_teach = InfoTips.fresh("bonus")
	_switch(true)
	show.begin()
	w.board.go_home()


## leaving : l'étage s'en va (ascenseur, étage reconstruit), sa grille n'a plus à se remplir.
func stop(leaving := false) -> void:
	_drop_stars(leaving)
	if not running():
		return
	var teach := _teach
	_teach = false  # les cartes restent retenues jusqu'à la sienne
	_switch(false)
	var pour := id == "pour" and not leaving and not halted()
	Telemetry.note("bonus", {"do": "end", "id": id, "s": snappedf((Time.get_ticks_msec() - _since) / 1000.0, 0.1),
		"gain": snappedf(GameState.journal.totals.get("earn", 0.0) - _earned, 0.01), "cut": leaving})
	id = ""
	idle = 0.0
	vein.bodies.clear()
	show.finish()
	if pour and not w.blocks.refill_pending:  # une grille laissée vide reçoit sa dalle
		w.blocks.resume()
	if is_instance_valid(w.board):
		w.board.go_home()
	if teach:
		InfoTips.bonus(w)
		w.hud.info.hold(false)


func _process(delta: float) -> void:
	if is_instance_valid(_stars) and (halted() or w.elevator.riding):
		_drop_stars(true)
	if not running():
		if _open() and not halted() and not w.elevator.riding and not Economy.is_boss(w.level_floor):
			idle += delta
		return
	if w.elevator.riding:
		stop(true)
		return
	var held := halted()
	if held != _held:
		_held = held
		_switch(not held)
		w.board.go_home()
	if held:
		return
	if id == "vein":
		_count -= delta
		if _count <= 0.0:
			_count = COUNT_GAP
			left = vein.left()
	else:
		left = maxf(left - delta, 0.0)
	show.tick(delta)
	if left <= 0.0:
		stop()


## Ce qui ne se lit pas à chaque image : trappes de l'extracteur, sac sans limite, cartes d'information retenues.
func _switch(on_now: bool) -> void:
	if _teach:
		w.hud.info.hold(on_now)
	if id == "vacuum":
		GameState.overfill = on_now
	elif id == "pour" and is_instance_valid(w.extractor):
		w.extractor.keep(on_now)
		if on_now:
			w.blocks.pour()


func _open() -> bool:
	return GameState.available("bonus") and GameState.tutorial >= Tutorial.STEPS.size()


## Le tout premier bonus reste à casser.
func _first() -> bool:
	return _open() and not GameState.journal.has(FIRST)


## Probabilité d'un bloc bonus à ce largage.
func _chance() -> float:
	var p := 0.0
	for step in Economy.base.bonuses.chances:
		if idle >= float(step[0]):
			p = float(step[1])
	return p


## Tirage pondéré parmi les bonus ouverts et utiles ici, jamais le dernier.
func _pick() -> String:
	var pool := IDS.filter(func(k: String) -> bool: return k != last and _ready_for(k))
	var r := 0.0
	for k in pool:
		r += float(cfg(k).weight)
	r *= randf()
	for k in pool:
		r -= float(cfg(k).weight)
		if r < 0.0:
			return k
	return Economy.base.bonuses.first


## Son étage est atteint.
static func unlocked(kind: String) -> bool:
	var at: Array = cfg(kind).at
	return GameState.phase > int(at[0]) or GameState.phase == int(at[0]) and GameState.max_floor >= int(at[1])


## Pourquoi le bonus offert par une mission ne peut pas partir ici et maintenant ; vide s'il peut.
func refused(kind: String) -> String:
	if busy():
		return "CLAIM_NOT_BONUS"
	if Economy.is_boss(w.level_floor):  # battu : plus rien à miner
		return "CLAIM_NOT_HERE"
	return "" if _ready_for(kind) else "CLAIM_NO_BLOCKS" if kind == "vein" else "CLAIM_NOT_HERE"


func _ready_for(kind: String) -> bool:
	if not unlocked(kind):
		return false
	match kind:
		"vacuum":
			return GameState.owns("vacuum")
		"vein":
			return BonusVein.worth(w)
	return true
