class_name ConsoleBonus
extends RefCounted
## Console : bonus de la salle (Bonuses) : `bonus <type>` le lance tout de suite, `bonus block` : un bloc bonus à la prochaine
## dalle, `bonus first` : le tout premier est à revoir, `bonus off` : fin du bonus en cours ; seul : l'état.

const HELP := "bonus [frenzy|haste|sale|sweep|pour|vacuum|column|vein|stars|block|first|off]"


static func run(w: MineFloor, args: PackedStringArray) -> String:
	var b := w.bonuses
	var what := args[1] if args.size() > 1 else ""
	match what:
		"":
			return "Bonus : %s · %d s sans bonus · premier %s" % [b.id + " " + b.clock() if b.running() else "aucun", int(b.idle),
				"cassé" if GameState.journal.has(Bonuses.FIRST) else "à venir"]
		"block":
			b.due = true
			return "Bloc bonus à la prochaine dalle"
		"first":
			GameState.journal.found.erase(Bonuses.FIRST)
			Settings.data.tips = Settings.get_value("tips").filter(func(id: String) -> bool: return id != "bonus")
			Settings.save()
			return "Premier bonus à revoir, carte comprise : prochaine dalle (dès le -23 de la phase 2)"
		"off":
			b.stop()
			return "Bonus fini"
	if what == "stars":  # le bloc cassé à cette place : l'envol, puis un bonus tiré
		b.broken([w.player.cam.global_transform.translated_local(Vector3(0, 0, -4)), w.player.cam.global_transform.translated_local(Vector3(0.6, 0.3, -4)),
			w.player.cam.global_transform.translated_local(Vector3(-0.6, -0.3, -4)), w.player.cam.global_transform.translated_local(Vector3(0, 0.6, -4)),
			w.player.cam.global_transform.translated_local(Vector3(0.3, -0.6, -4))] as Array[Transform3D])
		return "Étoiles"
	if not what in Bonuses.IDS:
		return HELP
	if Economy.is_boss(w.level_floor) or Economy.is_surface(w.level_floor) or w.elevator.riding or b.halted():
		return "Pas de bonus sur un boss, au 0, en ascenseur ni pendant une épreuve"
	if what == "vein" and not BonusVein.worth(w):
		return "Filon impossible : trop peu de blocs debout, ou un seul minerai à cet étage"
	b.start(what)
	return "Bonus : " + what
