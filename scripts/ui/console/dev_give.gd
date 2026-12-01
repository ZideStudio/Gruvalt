class_name DevGive
extends RefCounted
## Commande give de la console : des pépites d'un minerai, dans le stockage (s, par défaut) ou lâchées par
## l'extracteur de la salle (e), qui s'ouvre et les fait tomber sur la grille.

const MAX := 500  # pépites au plus par commande


## args : give <minerai> [n] [s|e]. Rend le message à afficher.
static func run(w: MineFloor, args: PackedStringArray) -> String:
	if args.size() < 2 or not Economy.data.materials.has(args[1]):
		return "give <%s> [n] [s|e]" % "|".join(Economy.data.materials.keys())
	var ore := args[1]
	var n := clampi(args[2].to_int() if args.size() > 2 and args[2].is_valid_int() else 10, 1, MAX)
	var into := args[args.size() - 1] if args.size() > 2 and not args[args.size() - 1].is_valid_int() else "s"
	var value := Economy.fragment_value(ore, GameState.max_floor)
	if into == "e":
		if not is_instance_valid(w.extractor) or not is_instance_valid(w.items):
			return "Pas d'extracteur ici"
		w.extractor.spit()
		var ex := w.extractor
		w._after(Extractor.OPEN, func():
			for k in n:
				var at := ex.to_global(Vector3(randf_range(-0.6, 0.6), -0.2, randf_range(-0.6, 0.6)))
				w.spawn_fragment(ore, value, at, Vector3(randf_range(-1, 1), -1.0, randf_range(-1, 1))))
		return "%d × %s lâchées par l'extracteur" % [n, ore]
	for k in n:
		GameState.deposit(ore, value)
	GameState.save_game()
	return "%d × %s dans le stockage" % [n, ore]
