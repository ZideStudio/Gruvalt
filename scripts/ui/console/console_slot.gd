class_name ConsoleSlot
extends RefCounted
## Commande « slot » (AdminConsole) : impose la ligne du prochain coup de la machine à sous (les gros gains sont rares), ou
## sa surchauffe.

const HELP := "slot <symbole|bars|cherries|lose|hot|reset>"
const LINES := {"bars": ["bar", "bar2", "bar3"], "cherries": ["cherry", "cherry", "bell"], "lose": ["bell", "heart", "diamond"]}


## slot <symbole> : trois fois ce symbole ; bars, cherries, lose : barres mêlées, deux cerises, perdu ; hot : surchauffe ;
## reset : surchauffe remise à zéro, où qu'on soit. Une ligne imposée refroidit aussi la machine : il n'y a plus qu'à tirer
## le levier. Rend le message à afficher.
static func run(w: MineFloor, args: PackedStringArray) -> String:
	var what := args[1] if args.size() > 1 else ""
	if what == "reset":
		_cool()
		return "Surchauffe remise à zéro : %d coups" % SlotMachine.spins_left()
	var m: SlotMachine = w.level.get_node_or_null("SlotMachine") if is_instance_valid(w.level) else null
	if m == null:
		return "Pas de machine à sous à cet étage"
	if not m.activated():
		return "Machine à sous à activer au terminal"
	if what == "hot":
		GameState.slot = {"used": int(GameState.value("slot_heat")),
			"until": Time.get_unix_time_from_system() + float(Economy.data.slot.period)}
		return "Machine à sous en surchauffe"
	var line: Array = LINES.get(what, [what, what, what])
	if not line[0] in SlotOdds.symbols():
		return "%s ; symboles : %s" % [HELP, ", ".join(PackedStringArray(SlotOdds.symbols()))]
	if SlotMachine.spins_left() == 0:
		_cool()
	m.forced = line
	return "Prochain coup : ×%d" % int(SlotOdds.payout(line))


static func _cool() -> void:
	GameState.slot = {"used": 0, "until": 0.0}
