class_name ConsoleCine
extends RefCounted
## Commandes de tournage de la console (AdminConsole) : mode cinématique du joueur (CineMode), retour à la cabine
## quand on s'est perdu en vol, gerbe de pépites projetées par le largage suivant (DevBurst).

const HELP := "cine [on|off] · respawn · burst [n] [minerai] [délai, ex. 2.5]"


## Rend le message à afficher.
static func run(w: MineFloor, args: PackedStringArray) -> String:
	var p := w.player
	match args[0]:
		"cine":
			var want := not p.cine.on if args.size() < 2 else args[1] == "on"
			p.cine.toggle(p, want)
			return "Mode cinématique : double saut pour voler, respawn si perdu" if want else "Mode cinématique coupé"
		"respawn":
			p.cine.land(p)
			p.cine.look = Vector2.ZERO
			p.global_position = w.arrival_point()
			p.rotation = Vector3(0, PI, 0)
			p.cam.rotation = Vector3.ZERO
			p.velocity = Vector3.ZERO
			return "Retour à la cabine"
		"burst":
			return DevBurst.run(w, args)
	return ""
