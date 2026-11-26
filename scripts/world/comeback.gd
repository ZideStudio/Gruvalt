class_name Comeback
extends Node
## Tombé au fond de la phase suivante (ElevatorCrash) : le grand écran accueille le prisonnier qui revient
## (« Déjà de retour ? »), jusqu'à ce qu'il soit sorti de la cabine depuis un moment ; puis l'accueil habituel.
## Revu à chaque chargement tant qu'il n'est pas sorti (GameState.comeback).
## TODO phase 3 : le kit de réparation de l'ascenseur, donné par le boss du -1 (Elevator.press).

const BG := Color(0.035, 0.045, 0.065)
const STAY := 15.0  # au moins ce temps après la sortie de la cabine (s)

var w: MineFloor
var _out := 0.0


func _init(world: MineFloor) -> void:
	w = world


func _ready() -> void:
	w.board.show_alert(tr("BACK_ALREADY"), BG, UiKit.TEXT, tr("BACK_ALREADY_SUB"))


func _process(delta: float) -> void:
	var e := w.elevator
	if e.riding or e._player_near():
		return
	_out += delta
	if _out >= STAY:
		GameState.comeback = false
		GameState.save_game()
		w.board.show_status()
		InfoTips.phase(w)  # « C'est reparti pour un tour »
		queue_free()
