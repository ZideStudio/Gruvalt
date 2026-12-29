class_name Comeback
extends Node
## Tombé au fond de la phase suivante (ElevatorCrash, ou console floor) : salle éteinte comme tout étage découvert
## (Arrival). Portes ouvertes, le grand écran se rallume seul le temps de la nouvelle Ascension (BoardPhase), puis
## s'éteint ; à la sortie de la cabine, les lumières reviennent et l'écran passe en même temps, en fondu, à « Déjà de
## retour ? », jusqu'à ce que le joueur soit sorti depuis un moment ; puis l'accueil et l'info de la phase
## (InfoTips.phase) ; un bonus lancé entre-temps écourte l'attente. Revu à chaque chargement tant qu'il n'est pas sorti (GameState.comeback).
## TODO phase 3 : le kit de réparation de l'ascenseur, donné par le boss du -1 (Elevator.press).

const BG := Color(0.035, 0.045, 0.065)
const STAY := 15.0  # au moins ce temps après la sortie de la cabine (s)
const FADE := 0.8  # fondu d'entrée de « Déjà de retour ? » (s)

var w: MineFloor
var _out := 0.0
var _arrival: Arrival  # salle éteinte jusqu'à la sortie de la cabine (ajoutée juste après nous)
var _played := false  # Ascension lancée, portes ouvertes
var _done := false  # Ascension finie
var _back := false  # « Déjà de retour ? » affiché


func _init(world: MineFloor) -> void:
	w = world


func _ready() -> void:
	_find.call_deferred()


func _find() -> void:
	for c in get_parent().get_children():
		if c is Arrival:
			_arrival = c


## Lumières revenues (ou jamais éteintes : rechargé après la sortie de la cabine).
func _lit() -> bool:
	return not is_instance_valid(_arrival) or _arrival.lit


func _process(delta: float) -> void:
	var e := w.elevator
	if not _played:
		if e.is_open and not e.riding:
			_played = true
			w.board.screen.visible = true  # dans le noir : seul l'écran s'allume
			BoardPhase.play(w.board, GameState.phase, GameState.prestige, GameState.prestige_extra, _ascended)
		return
	if not _back:
		if _done and _lit():
			_back = true
			w.board.screen.visible = true
			w.board.show_alert(tr("BACK_ALREADY"), BG, UiKit.TEXT, tr("BACK_ALREADY_SUB"))
			var root := w.board.screen.root
			root.modulate.a = 0.0
			root.create_tween().tween_property(root, "modulate:a", 1.0, FADE)
		return
	if e.riding or e._player_near():
		return
	_out += delta
	if _out >= STAY or w.bonuses.running():  # un bonus : le grand écran est pour lui
		GameState.comeback = false
		GameState.save_game()
		w.board.show_status()
		InfoTips.phase(w)  # « C'est reparti pour un tour »
		queue_free()


## Ascension finie : l'écran attend les lumières, éteint.
func _ascended() -> void:
	_done = true
	if not _lit():
		w.board.screen.visible = false
