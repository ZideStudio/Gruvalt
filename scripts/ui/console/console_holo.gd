class_name ConsoleHolo
extends RefCounted
## Console `holo [on|off]` : un hologramme de test (Holograms.test) qui rejoue nos propres poses quelques secondes plus
## tard, sans groupe : pour régler son allure, ses fondus (cabine, blocs, rapprochement, épreuve) et ses faisceaux.


## Rend le message à afficher.
static func run(w: MineFloor, args: PackedStringArray) -> String:
	var want := not is_instance_valid(w.holos.test) if args.size() < 2 else args[1] == "on"
	if w.holos.toggle_test(want):
		return "Hologramme de test : il refait nos gestes %d s plus tard" % int(Holograms.ECHO)
	return "Hologramme de test retiré"
