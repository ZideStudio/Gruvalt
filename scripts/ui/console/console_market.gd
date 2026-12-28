class_name ConsoleMarket
extends RefCounted
## Console : pénurie forcée (Shortage) et cours suivant, sans attendre les 5 minutes d'un cycle.

const HELP := "shortage [minerai|off] · market"


static func run(w: MineFloor, args: PackedStringArray) -> String:
	if not Market.is_open():
		return "Bourse fermée (premier bloc de cuivre)"
	if args[0] == "market":  # le cours change tout de suite
		Market.align(0.0, true)
		return "Nouveau cours" + _state()
	var m := args[1] if args.size() > 1 else ""
	if m == "off":
		Shortage.stop()
	elif m.is_empty():
		var list := Shortage.candidates()
		if list.is_empty():
			return "Aucune pénurie ne vaudrait une redescente depuis le %d : shortage <minerai> pour la forcer" % MarketAdvice.home()
		Shortage.start(list.pick_random())
	elif Economy.data.materials.has(m):
		Shortage.start(m)
	else:
		return "shortage [%s|off]" % "|".join(Economy.data.materials.keys())
	Market.refresh()
	if not Shortage.ore().is_empty():
		InfoTips.shortage(w)
	return "Bourse" + _state()


static func _state() -> String:
	var b := MarketAdvice.best()
	var short := " · pénurie : %s ×%s, %s" % [Shortage.ore(), Shortage.mult(), Shortage.clock()] if not Shortage.ore().is_empty() else " · pas de pénurie"
	return "%s · vente recommandée : %d (%s, +%d %%)" % [short, b.floor, b.ore, roundi(b.gain * 100.0)]
