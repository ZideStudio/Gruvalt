class_name BossFrenzy
extends Node
## Épreuves d'un boss (BossTrial), par salves : une seule entre deux faces, ou la frénésie des boss à quatre faces
## (balance.json : frenzy), enchaînée, chacune annoncée par « ÉPREUVE 2/5 ! » et son nom sur un fond qui file
## (RoomTrial.rush, BoardRush). Tirage (Trials.for_boss) : chacune une fois avant qu'une autre ne revienne, les
## nouveautés de ce boss toujours jouées (Economy.boss_debuts). L'Écho, s'il est tiré, est toujours la dernière de la
## salve (sa musique électro persiste pendant les faces et les blocs qui suivent).

signal done(fails: int)  ## salve finie, avec le nombre d'épreuves ratées

var trial: BossTrial
var w: MineFloor
var index := 0  # épreuve en cours de la salve, à partir de 0
var count := 1
var played := []  # épreuves déjà jouées pendant ce boss (le cycle en cours)
var debuts := []  # nouvelles à ce boss, pas encore jouées
var _slots := 0  # places restantes dans le combat, celle en cours comprise
var _fails := 0


func _init(boss: BossTrial) -> void:
	trial = boss
	w = boss.w
	debuts = Trials.playable(Economy.boss_debuts(boss.floor_num))


## Salve de n épreuves ; slots : places restantes dans le combat, cette salve comprise.
func run(n: int, slots: int) -> void:
	count = n
	_slots = slots
	_fails = 0
	index = 0
	_start()


## Console : la salve s'arrête après l'épreuve en cours.
func halt() -> void:
	count = index + 1


func _start() -> void:
	var last := index == count - 1
	var kinds := Trials.playable(Economy.boss_trials(trial.floor_num))
	if not last:  # l'Écho clôt la salve : sa version électro, réussi, couvre la suite du combat
		kinds = kinds.filter(func(k): return k != "echo")
	var due: Array = debuts.filter(func(k): return last or k != "echo")
	var fresh := kinds.filter(func(k): return not k in played)
	if fresh.is_empty() and not played.is_empty():  # toutes jouées : un nouveau cycle, sans rejouer la dernière d'affilée
		played = [played.back()]
		fresh = kinds.filter(func(k): return not k in played)
	if due.size() >= _slots:  # plus de place que pour les nouveautés : elles seules
		fresh = due.duplicate()
	if last and "echo" in debuts:
		fresh = ["echo"]
	var ev := w.trials.for_boss(int(trial.spec.trial), fresh if not fresh.is_empty() else kinds, trial.lights)
	played.append(ev.kind)
	debuts.erase(ev.kind)
	_slots -= 1
	if count > 1:
		ev.rush = Vector2i(index + 1, count)
	ev.ended.connect(_on_ended)


func _on_ended(won: bool) -> void:
	_fails += int(not won)
	index += 1
	if index < count:
		_start()
	else:
		done.emit(_fails)
