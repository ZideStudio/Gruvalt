class_name NeedsRunner
extends Node
## Fait avancer les besoins vitaux (Needs) avec le temps de jeu : en pause, dans la cabine en route ou pendant
## l'accueil de la phase, rien ne compte. Annonce les besoins devenus critiques (HUD, malus).

signal critical(id: String)
signal relieved(id: String)
signal done(id: String)  ## une tâche de besoin menée jusqu'au bout (manger, boire, dormir, toilettes) : le tutoriel la suit

var w: MineFloor
var effects: NeedsEffects
var sleeping := false  # dodo en cours (SleepSequence)
var use: NeedUse  # action en cours (toilettes)
var lying := Pose.STAND  # couché (Pose.BED, Pose.FLOOR) le temps du dodo, montré aux autres (SleepSequence)
var tutorial: NeedsTutorial  # leçons forcées, une par besoin


func _init(world: MineFloor) -> void:
	w = world
	name = "NeedsRunner"


func _process(delta: float) -> void:
	if GameState.comeback or GameState.intro or w.elevator.riding or w.rival.size() > 0:
		return
	for id in Needs.advance(delta):
		critical.emit(id)


## Soulage un besoin (robinet, panini, toilettes, lit) et le fait savoir.
func relieve(id: String, share := 1.0) -> void:
	Needs.relieve(id, share)
	GameState.journal.record("need_" + id)
	relieved.emit(id)


## Pourquoi les postes (robinet, micro-ondes, toilettes, lit) sont refusés maintenant, ou "" : boss pas encore battu
## sur l'étage, épreuve en cours.
func locked() -> String:
	if GameState.phase < 2:
		return ""
	var f := w.level_floor
	if Economy.is_boss(f) and not (GameState.boss_beaten(f) or GameState.kicked == f):
		return tr("NEED_BLOCK_BOSS")
	if is_instance_valid(w.trials.current):
		return tr("NEED_BLOCK_TRIAL")
	return ""


func busy() -> bool:
	return sleeping or is_instance_valid(use)


## Lance une action de besoin : le joueur est tenu `time` s, abaissé de `squash`, sans regarder sous `pitch_min`.
func start(time: float, squash: float, pitch_min: float, done: Callable) -> void:
	if busy():
		return
	use = NeedUse.new()
	use.w = w
	use.time = time
	use.squash = squash
	use.pitch_min = pitch_min
	use.done = done
	add_child(use)


func _ready() -> void:
	effects = NeedsEffects.new(w)
	add_child(effects)
	tutorial = NeedsTutorial.new(w)
	add_child(tutorial)


## Posture montrée aux autres joueurs (Pose.posture) : couché pendant le dodo, assis aux toilettes (seule NeedUse).
func posture() -> int:
	if lying != Pose.STAND:
		return lying
	return Pose.SIT if is_instance_valid(use) else Pose.STAND
