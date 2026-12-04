class_name ConsoleNeeds
extends RefCounted
## Console : `needs` (jauges en %), `needs <besoin|all> <n>` (jauge à n %), `needs <besoin|all> +n` / `-n` (n points de
## plus ou de moins), `needs reset` (tout soulagé), `needs tuto [reset|<leçon>]` (leçons forcées faites, remises à
## zéro ou une seule refaite). Besoins : food, drink, sleep, bladder, bowel.


static func run(world: MineFloor, args: PackedStringArray) -> String:
	if args.size() >= 2 and args[1] == "reset":
		GameState.needs = {}
		return "Besoins soulagés"
	if args.size() >= 2 and args[1] == "tuto":
		return _tuto(args)
	if args.size() >= 3 and (args[1] in Needs.IDS or args[1] == "all"):
		var ids: Array = Needs.IDS if args[1] == "all" else [args[1]]
		for id in ids:
			var v := args[2].to_float() / 100.0
			var k := Needs.level(id) + v if args[2].begins_with("+") or args[2].begins_with("-") else v
			Needs.set_level(id, k)
			world.needs.relieved.emit(id)
	var out := []
	for id in Needs.IDS:
		out.append("%s %d %%%s" % [id, roundi(Needs.level(id) * 100.0), "" if Needs.unlocked(id) else " (éteint)"])
	return " · ".join(out)


static func _tuto(args: PackedStringArray) -> String:
	if args.size() >= 3 and args[2] == "reset":
		GameState.needs_tuto = []
	elif args.size() >= 3:
		GameState.needs_tuto.erase(args[2])
	return "Leçons faites : %s" % ", ".join(PackedStringArray(GameState.needs_tuto))
