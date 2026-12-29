class_name BossFlee
extends RefCounted
## Quitter un boss (BossTrial) : du début de l'alerte à la fin du combat, le bouton d'appel de l'ascenseur, hors
## tension, luit en rouge, « Fuir le boss » ; pressé, le combat est perdu sur-le-champ, comme au temps écoulé, et les
## portes s'ouvrent après le message. Pendant une épreuve du boss, elle s'arrête d'abord, ratée (RoomTrial.abort).

const COLOR := Color(0.95, 0.07, 0.05)
const MARK := "flee"  # métadonnée du bouton armé : E le presse même quand une épreuve capte le réticule (Player.pointer)

var trial: BossTrial
var w: MineFloor
var fled := false


func _init(boss: BossTrial) -> void:
	trial = boss
	w = boss.w


static func armed(button: Object) -> bool:
	return is_instance_valid(button) and button.has_meta(MARK)


## Bouton rouge, prêt à servir, ou rendu à l'ascenseur.
func arm(on: bool) -> void:
	var b := w.call_button
	if not is_instance_valid(b) or on == armed(b):
		return
	if on:
		b.set_meta(MARK, true)
		b.set_meta("on_press", _press)
		b.set_meta("hint", "BOSS_FLEE")
	else:
		for key in [MARK, "on_press", "hint"]:
			b.remove_meta(key)
	w.light_call_button(w.elevator.powered)


func _press() -> void:
	match trial.phase:
		BossTrial.Phase.TITLE, BossTrial.Phase.FIGHT, BossTrial.Phase.SCATTER, BossTrial.Phase.RETURN:
			fled = true
			trial.lose()
		BossTrial.Phase.TRIAL:  # la fin de l'épreuve (BossTrial._on_trials) mène à la défaite
			fled = true
			arm(false)
			trial.frenzy.halt()
			w.trials.abort()
