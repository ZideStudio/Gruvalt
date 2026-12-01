class_name ConsoleSkins
extends RefCounted
## Commandes cosmétiques de la console (AdminConsole) : saison forcée, DLC simulé, skins oubliés. Saison et DLC restent
## dans le fichier du mode dev (AdminConsole.DEV_FILE), effacés par logout.

const HELP := "season [christmas|newyear|easter|halloween|off|auto] · dlc [on|off] · skins reset"


## Surcharges retenues, appliquées à l'ouverture de la console (avant le premier étage).
static func load_dev(d: Dictionary) -> void:
	Seasons.forced = str(d.get("season", ""))
	Cosmetics.dlc_forced = bool(d.get("dlc", false))


## Vrai si la commande est l'une des nôtres.
static func run(c: AdminConsole, args: PackedStringArray) -> bool:
	match args[0]:
		"season":  # season [id|off|auto] : sans argument, la saison du jour et les périodes de l'année
			if args.size() < 2:
				var y: int = Time.get_date_dict_from_system().year
				var spans := Seasons.ids().map(func(id): return "%s %s" % [id, Seasons.span(id, y)])
				var now := Seasons.current()
				c._print("Saison : %s%s · %s" % [now if not now.is_empty() else "aucune",
					" (forcée)" if not Seasons.forced.is_empty() else "", " · ".join(spans)])
				return true
			var s := args[1]
			if s != "off" and s != "auto" and not s in Seasons.ids():
				c._print("Saison inconnue : " + s)
				return true
			Seasons.forced = "" if s == "auto" else s
			_store()
			c.world.season_check(true)
			c._print("Saison : %s, skin de salle : %s" % [s, Cosmetics.worn("room")])
		"dlc":  # dlc [on|off]
			Cosmetics.dlc_forced = args.size() < 2 or args[1] != "off"
			_store()
			Cosmetics.changed.emit()
			c._print("DLC " + ("possédé" if Cosmetics.dlc_forced else "non possédé"))
		"skins":  # skins reset
			if args.size() < 2 or args[1] != "reset":
				c._print("skins reset : skins gagnés et choix oubliés")
				return true
			Cosmetics.reset()
			c.world.season_check(true)
			c._print("Skins remis à zéro")
		_:
			return false
	return true


static func _store() -> void:
	var d = GameState._read_save(AdminConsole.DEV_FILE)
	if not d is Dictionary:
		return
	d.season = Seasons.forced
	d.dlc = Cosmetics.dlc_forced
	GameState._write_save(AdminConsole.DEV_FILE, d)
