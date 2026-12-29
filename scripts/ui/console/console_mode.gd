class_name ConsoleMode
extends RefCounted
## Console : édition du jeu (Edition). `mode [demo|beta|off|auto]` : démo, bêta fermée, jeu complet (off) ou celle du
## build (auto), retenue dans le fichier du mode dev (DevFile). La partie se recharge comme au lancement : emplacements
## de cette édition, écran d'accueil si elle est plus complète que la précédente. `mode welcome [demo|beta]` : cet
## écran, comme en venant de cette édition, sans rien changer.

const HELP := "mode [demo|beta|off|auto] · mode welcome [demo|beta]"


static func run(w: MineFloor, args: PackedStringArray) -> String:
	var a := args[1] if args.size() > 1 else ""
	match a:
		Edition.DEMO, Edition.BETA, Edition.OFF, Edition.AUTO:
			force(w, a)
		"welcome":
			var from := args[2] if args.size() > 2 and args[2] == Edition.BETA else Edition.DEMO
			WelcomeScreen.open.call_deferred(w, from)  # une fois la console et le menu refermés
		"":
			pass
		_:
			return HELP
	return _state()


## Édition m, tout de suite : le groupe est quitté (on n'y joue qu'avec la même), la partie en cours sauvegardée.
static func force(w: MineFloor, m: String) -> void:
	var before := Edition.mode()
	if m == Edition.forced:
		return
	GameState.save_game()
	Edition.forced = m
	DevFile.store({"mode": m})
	if Edition.mode() == before:
		return
	Telemetry.check()
	Net.leave_group()
	GameState.reload()
	w.restart()
	if not GameState.upgraded.is_empty():
		WelcomeScreen.open.call_deferred(w)


static func _state() -> String:
	var m := Edition.mode()
	return "Édition : %s%s · emplacements : %d" % [m if not m.is_empty() else "complète",
		"" if Edition.forced == Edition.AUTO else " (forcée)", GameState.slots()]
