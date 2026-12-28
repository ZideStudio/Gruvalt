class_name ConsoleStory
extends RefCounted
## Commandes de la fin de la phase 2 (AdminConsole) : tableau électrique (Fuses, FuseBox), morts dehors (DeathFall).
## Le tourbillon du boss : skipboss au -1 de la phase 2 ; la montée au 0 : floor 0.

const HELP := "fuse [kit | swap | <light|doors> <burnt|good|none>] · deaths <n> · die"


## Rend le message à afficher.
static func run(w: MineFloor, args: PackedStringArray) -> String:
	match args[0]:
		"fuse":
			return _fuse(w, args)
		"deaths":
			GameState.outside_deaths = maxi(0, int(args[1]) if args.size() > 1 else 0)
			GameState.save_game()
			return "Morts dehors : %d" % GameState.outside_deaths
		"die":
			DeathFall.begin(w)
			return "Mort"
	return ""


## fuse kit : caisse prise, tournevis en main, capot dévissé ; fuse swap : fusibles échangés (grillé aux portes) ;
## fuse <light|doors> <burnt|good|none>.
static func _fuse(w: MineFloor, args: PackedStringArray) -> String:
	if args.size() > 1 and args[1] == "kit":
		if GameState.phase != 2:
			return "Phase 2 seulement"
		GameState.toolbox = "taken"
		GameState.screws = 0
		GameState.carry("screwdriver", true)
		w.player.equip(Player.Tool.SCREWDRIVER)
	elif args.size() > 1 and args[1] == "swap":
		GameState.fuses.light = "good"
		GameState.fuses.doors = "burnt"
		GameState.broken.clear()
	elif args.size() > 2:
		var holder := args[1]
		if not holder in ["light", "doors"]:
			return "Porte-fusible : light, doors"
		var f: String = GameState.fuses.get(holder, "")
		match args[2]:
			"burnt", "good":
				for h in Fuses.HOLDERS:  # un fusible n'est qu'à une place
					if GameState.fuses.get(h, "") == args[2]:
						GameState.fuses[h] = ""
				GameState.carry("fuse_" + args[2], false)
				if not f.is_empty() and f != args[2]:
					GameState.carry("fuse_" + f, true)  # celui qu'il tenait passe dans l'inventaire
				GameState.fuses[holder] = args[2]
			"none":
				GameState.fuses[holder] = ""
				if not f.is_empty():
					GameState.carry("fuse_" + f, true)
			_:
				return "Fusible : burnt, good, none"
	GameState.save_game()
	if w.elevator.fuses:
		w.elevator.fuses.rebuild()
	return "Fusibles : %s, cassés : %s, morts dehors : %d" % [GameState.fuses, GameState.broken, GameState.outside_deaths]
