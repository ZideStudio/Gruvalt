class_name AdminConsole
extends CanvasLayer
## Console admin (mode dev), gardée dans les versions exportées. S'ouvre avec la touche sous Échap (² / `) ou F1 ; les
## commandes sont toujours rappelées en haut. Une commande validée referme la console, et le menu s'il est ouvert
## (sauf `net` seule : l'état du réseau reste affiché pour se lire) ; flèche du haut : la dernière commande revient.
## Fermée tant que le code n'a pas été tapé au clavier de l'ascenseur, puis OK (Elevator.press) : les joueurs des
## versions exportées n'y ont pas accès ; ² et F1 restent alors sans effet. Le code tapé est retenu (DEV_FILE) : la
## console reste ouverte d'une session à l'autre, jusqu'à logout.

const COMMANDS := "money [n] · give <minerai> [n] [s|e] · floor [auto] <étage> [phase : 1, 2, 3] [prestige] [supplémentaire] · pick <palier> · boss · skipboss · trial [moves|colors|fill|pressure|targets|dino|rain|freeze|anomaly|echo|lasers|flight|gas|stealth|flood] [niveau] · trial group [type] [niveau] [participants] · skiptrial · ascension [phase] [prestige] [bonus] · reset · resetall · tips · missions [new] · news · net [host|open|close|invite [nom]|join|leave|ping|say <texte>|spectate] · " + ConsoleSkins.HELP + " · " + ConsoleCine.HELP + " · " + ConsoleStory.HELP + " · " + ConsoleMaintenance.HELP + " · " + ConsoleSlot.HELP + " · " + ConsoleMarket.HELP + " · " + ConsoleBonus.HELP + " · holo [on|off] · logout"
## SHA-256 du code de l'ascenseur : seule son empreinte est dans le jeu exporté.
const CODE := "41c8fa7d060badc5618a28326dc00cf07e1ce22a79a94a1fed94f271d3127447"
## Code retenu, chiffré comme les sauvegardes : on garde le code lui-même (vérifié par CODE), pas un simple drapeau, pour
## que personne ne fabrique ce fichier sans le connaître.
const DEV_FILE := "user://dev.sav"

static var unlocked := false  # code tapé sur l'ascenseur (aussi pour le raccourci F9 de MineFloor)
static var _live: AdminConsole  # la console en service (note)
var world: MineFloor
var panel := PanelContainer.new()
var help := Label.new()
var output := Label.new()
var input := LineEdit.new()
var _lines := PackedStringArray()
var _last := ""  # dernière commande validée


func _ready() -> void:
	_live = self
	var d = GameState._read_save(DEV_FILE)
	if not unlocked:
		unlocked = d is Dictionary and str(d.get("code", "")).sha256_text() == CODE
	if unlocked and d is Dictionary:
		ConsoleSkins.load_dev(d)  # saison et DLC forcés
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS  # utilisable depuis le menu, partie en pause
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.visible = false
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	help.text = COMMANDS
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.modulate = Color(1, 1, 1, 0.6)
	for c in [help, output, input]:
		c.add_theme_font_size_override("font_size", UiKit.size(10))
	output.visible = false
	input.text_submitted.connect(_run)
	input.gui_input.connect(_on_key)
	box.add_child(help)
	box.add_child(output)
	box.add_child(input)


func _input(e: InputEvent) -> void:
	if not unlocked or not e.is_action_pressed("console"):
		return
	get_viewport().set_input_as_handled()
	_show(not panel.visible)


## Fermée devant un écran (Hud.screen_view : terminal…), la vue écran reste : souris libre (pioche du jeu), joueur immobile.
func _show(on: bool) -> void:
	panel.visible = on
	var view := world.player.hud.screen_view
	world.player.locked = on or view
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if on or view else Input.MOUSE_MODE_CAPTURED
	if on:
		input.grab_focus()
	else:
		input.release_focus()


## Flèche du haut : la dernière commande, prête à être relancée ou corrigée.
func _on_key(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_UP and not _last.is_empty():
		input.text = _last
		input.caret_column = _last.length()
		input.accept_event()


## Ligne de debug, lue seulement à l'ouverture de la console (une fois débloquée) : rien pour les joueurs.
static func note(text: String) -> void:
	if unlocked and is_instance_valid(_live):
		_live._print(text)


func _print(text: String) -> void:
	_lines.append(text)
	if _lines.size() > 6:
		_lines.remove_at(0)
	output.text = "\n".join(_lines)
	output.visible = true


func _run(text: String) -> void:
	input.clear()
	var args := text.strip_edges().split(" ", false)
	if args.is_empty():
		return
	_last = text.strip_edges()
	_command(args)
	if args[0] == "net" and (args.size() == 1 or args[1] == "spectate"):
		return  # l'état du réseau reste affiché, pour se lire
	if world.menu.is_open:
		world.menu.close()
	_show(false)


## Touches de l'ascenseur jusqu'à OK : finies par le code, elles déverrouillent la console (et F9), retenue jusqu'à logout.
static func unlock(keys: String) -> bool:
	if unlocked:
		return false
	for i in keys.length():
		var code := keys.substr(i)
		if code.sha256_text() == CODE:
			unlocked = true
			GameState._write_save(DEV_FILE, {"code": code})
			return true
	return false


func _command(args: PackedStringArray) -> void:
	var has_n := args.size() > 1
	var n := args[1].to_float() if has_n else 0.0
	var d := Economy.data
	match args[0]:
		"money":
			GameState.money += n if has_n else 1000.0
			_print("Argent : %d $" % int(GameState.money))
		"needs":  # needs [besoin|all n | +n | -n | reset | tuto]
			_print(ConsoleNeeds.run(world, args))
		"give":  # give <minerai> [n] [s|e] : au stockage, ou lâchées par l'extracteur
			_print(DevGive.run(world, args))
		"pick":
			GameState.pickaxe = clampi(int(n), 0, d.pickaxes.size() - 1)
			world.player.pick.refresh()
			_print("Pioche : %s" % Economy.pickaxe(GameState.pickaxe).name)
		"boss":
			if not Economy.is_boss(GameState.floor_num):
				_print("Pas de boss à cet étage")
				return
			GameState.bosses.erase(GameState.floor_num)
			GameState.kicked = 0
			world.build_level(GameState.floor_num)
			_print("Boss du %d relancé" % GameState.floor_num)
		"trial":  # trial [type] [niveau] [morceau d'Écho] : au hasard et au niveau de l'étage par défaut ; trial group : épreuve commune
			if args.size() > 1 and args[1] == "group":  # seul aussi : synchrone, l'hologramme de test (holo) y entre
				var first := ""  # trial group [type] [niveau] [participants] : ce type à ce niveau pour tout le groupe (sinon : les nôtres)
				var lv := 0
				var bots := 0  # seul : nombre de faux participants (sinon 2 à TrialBots.MAX)
				for a in args.slice(2):
					if a.is_valid_int() and lv > 0:
						bots = clampi(a.to_int(), 2, Seating.MAX - 1)
					elif a.is_valid_int():
						lv = clampi(a.to_int(), 1, 3)
					else:
						first = a
				var why := world.trials.sync.trigger(first, lv, true, bots)
				var to := "imposée à tout le groupe" if world.trials.sync.active() else "seul, faux participants (holo : hologramme)"
				_print(why if not why.is_empty() else "Épreuve commune : %s, niveau %d, %s" \
						% [world.trials.last, world.trials.current.level, to])
				return
			var kind := ""
			var level := maxi(Economy.trial_level(GameState.floor_num), 1)
			var song := 0
			var ints := 0
			for a in args.slice(1):
				if not a.is_valid_int():
					kind = a
				elif ints == 0:
					level = a.to_int()
					ints = 1
				else:
					song = a.to_int()
			var err := world.trials.start(kind, level, song)
			_print(err if not err.is_empty() else "Épreuve %s, niveau %d" % [world.trials.last, clampi(level, 1, 3)] \
					+ (", morceau %d" % song if song > 0 else ""))
		"reset":
			GameState.reset()
			world.restart()
			_print("Sauvegarde réinitialisée")
		"resetall":
			GameState.reset()
			Settings.reset()
			world.restart()
			_print("Sauvegarde et paramètres réinitialisés")
		"floor":  # floor [auto] <étage> [phase : 1, 2, 3] [prestige] [supplémentaire] ; au-delà de 3, la phase est omise
			var auto := args.size() > 2 and args[1] == "auto"
			var at := args.slice(2 if auto else 1)
			if at.size() > 1 and int(at[1]) > 3:  # floor auto -33 13 26 : un prestige, donc la phase 3
				at.insert(1, "3")
			_floor(int(at[0]) if at.size() > 0 else 0, int(at[1]) if at.size() > 1 else GameState.phase, auto,
				int(at[2]) if at.size() > 2 else -1, int(at[3].trim_prefix("+")) if at.size() > 3 else 0)
		"skipboss":
			var boss := world.level.get_children().filter(func(c): return c is BossTrial)
			_print("Boss battu" if not boss.is_empty() and boss[0].skip() else "Pas de boss en cours")
		"skiptrial":
			_print("Épreuve gagnée" if world.trials.skip() else "Pas d'épreuve en cours")
		"ascension":  # ascension [phase] [prestige] [bonus] : écran de nouvelle Ascension (BoardPhase)
			BoardPhase.play(world.board, int(args[1]) if args.size() > 1 else GameState.phase,
				int(args[2]) if args.size() > 2 else 0, int(args[3].trim_prefix("+")) if args.size() > 3 else 0)
		"net":
			_net(args)
		"holo":
			_print(ConsoleHolo.run(world, args))
		"cine", "respawn", "burst":
			_print(ConsoleCine.run(world, args))
		"fuse", "deaths", "die":
			_print(ConsoleStory.run(world, args))
		"slot":
			_print(ConsoleSlot.run(world, args))
		"shortage", "market":
			_print(ConsoleMarket.run(world, args))
		"bonus":
			_print(ConsoleBonus.run(world, args))
		"maintenance":
			var said := ConsoleMaintenance.run(world, args, _floor)
			if not said.is_empty():
				_print(said)
		"tips":
			Settings.data.erase("tips")
			Settings.save()
			_print("Astuces remises à zéro")
		"missions":  # missions [new] : toutes finies, ou de nouveaux contrats pour l'étage atteint
			var j := GameState.journal
			if args.size() > 1 and args[1] == "new":
				j.found.erase("missions:%d:%d" % [GameState.phase, GameState.max_floor])
				Missions.arrive()
				_print("Nouveaux contrats")
			else:
				for m in j.missions:
					m.n = m.goal
				j.changed.emit()
				_print("Missions finies")
		"news":
			GameState.journal.seen.clear()
			GameState.journal.changed.emit()
			_print("Notifications remises")
		"logout":  # mode dev quitté : code oublié, ², F1 et F9 sans effet jusqu'au prochain code
			unlocked = false
			world.player.cine.toggle(world.player, false)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(DEV_FILE))
			ConsoleSkins.load_dev({})
			world.season_check(true)
		_:
			if not ConsoleSkins.run(self, args):
				_print("Commande inconnue : " + args[0])


## net [host|open|close|invite [nom]|join|leave|ping|say <texte>|spectate] : le groupe (multijoueur) sans son menu.
func _net(args: PackedStringArray) -> void:
	var sub := args[1] if args.size() > 1 else ""
	var rest := " ".join(args.slice(2))
	match sub:
		"":
			_print(_net_status())
		"host":
			Net.create_group()
			_print("Groupe demandé" if Net.online() else _net_status())
		"open", "close":
			Net.set_open(sub == "open")
			_print("Ouvert à tes amis" if Settings.get_value("friends_open") else "Fermé à tes amis")
		"invite":
			if rest.is_empty():
				Net.invite_dialog()
				_print("Fenêtre d'invitation de Steam")
				return
			var friends := Net.friends()
			if friends.is_empty():
				_print("Aucun ami Steam sur ce compte : ajoute l'autre compte en ami dans Steam")
				return
			for f in friends:  # n'importe où dans le pseudo affiché, sans tenir compte de la casse
				if str(f[1]).findn(rest) >= 0:
					var sent := Net.invite(f[0])
					_print(("Invité : %s%s" if sent else "Invitation impossible (pas de groupe ? net host) : %s%s")
						% [f[1], "" if f[2] else " (hors ligne)"])
					return
			var names := PackedStringArray()
			for f in friends.slice(0, 12):
				names.append(str(f[1]) + ("" if f[2] else " (hors ligne)"))
			_print("Aucun ami nommé %s. Tes amis Steam : %s" % [rest, ", ".join(names)])
		"join":
			if Net.invites.is_empty():
				_print("Aucune invitation reçue")
			else:
				Net.join_group(Net.invites.keys()[-1])
				_print("Groupe demandé")
		"leave":
			Net.leave_group()
			_print("Groupe quitté")
		"ping":
			Net.ping_all()
			_print("Ping envoyé : `net` pour les temps")
		"spectate":
			_print(ConsoleSpectate.report(world))
		"say":
			if not Net.say(rest):
				_print("Message refusé (vide, trop rapide ou hors groupe)")
		_:
			_print("net [host|open|close|invite [nom]|join|leave|ping|say <texte>|spectate]")


func _net_status() -> String:
	if not Net.online():
		var why := (" : " + tr(Net.error) if not Net.error.is_empty() else "")
		return "Hors ligne" + why + ("\n" + Net.detail if not Net.detail.is_empty() else "")
	var lines := PackedStringArray(["%s · moi : %s (code ami %d)" % [Net.link.mode(), Net.my_name(), _code(Net.me())]])
	if not Net.error.is_empty():
		lines.append(tr(Net.error))
	if not Net.in_group():
		var from := PackedStringArray()
		for lobby in Net.invites:
			from.append(Net.name_of(Net.invites[lobby]))
		lines.append("Pas de groupe · invitations reçues : %s" % (", ".join(from) if not from.is_empty() else "aucune"))
		var friends := Net.friends()
		var names := PackedStringArray()
		for f in friends.slice(0, 12):
			names.append("%s [%d]%s" % [f[1], _code(f[0]), "" if f[2] else " (hors ligne)"])
		lines.append("Amis Steam : " + (", ".join(names) if not names.is_empty() else "aucun"))
		return "\n".join(lines)
	lines.append("Groupe %d · %s · hôte : %s" % [Net.link.lobby, "ouvert aux amis" if Net.link.data("t") == "1" else "sur invitation",
		Net.name_of(Net.link.owner())])
	var seats := PackedStringArray()
	for id in Net.seats:
		var i := Net.info(id)
		seats.append("%s (%s, P%s)" % [Net.name_of(id), i.get("f", "?"), i.get("p", "?")])
	lines.append("Places : " + " → ".join(seats))
	lines.append("Gauche : %s · droite : %s" % [_who(Net.left), _who(Net.right)])
	for id in Net.members():
		if id != Net.me():
			var s := Net.guard.stats(id)
			lines.append("%s : %s · ping %s ms · reçu %d o · envoyé %d o · refusés %d" % [Net.name_of(id),
				Net.link.route(id), str(Net.rtt.get(id, "-")), s.rx, s.tx, s.dropped])
	return "\n".join(lines)


## Code ami Steam (identifiant de compte, unique, contrairement au pseudo) : ce qu'on tape dans « Ajouter un ami ».
static func _code(id: int) -> int:
	return id - 76561197960265728 if id > 76561197960265728 else id


func _who(id: int) -> String:
	return Net.name_of(id) if id else "personne"


## Étage f de la phase p, construit directement, joueur dans la cabine portes ouvertes ; le 0 seul se rejoint en
## montant du -1 (sa porte qui force, puis la chute). auto : avec la partie du joueur moyen à cet étage (DevStates).
func _floor(f: int, p: int, auto := false, prestige := -1, extra := 0) -> void:
	if not Economy.has_phase(p):
		_print("Pas de phase %d" % p)
		return
	for c in world.elevator.get_children():
		if c is ElevatorCrash or c is ElevatorExpress:  # chute ou trajet express en cours
			c.free()
	world.elevator.express = null
	Economy.set_phase(p)  # bornes de la phase demandée
	var low := int(Economy.data.floor_min)
	var top := int(Economy.data.last_floor) + (1 if Economy.has_phase(p + 1) or Economy.data.get("reset", false) else 0)
	Economy.set_phase(GameState.phase)
	if f < low or f > top:
		_print("Phase %d : étages %d à %d" % [p, low, top])
		return
	var fell := f == low and p > 1  # le fond d'une phase suivante : comme tombé du 0 (ElevatorCrash), sans la chute
	if p != GameState.phase or fell:
		var shaft := p != GameState.phase
		GameState.start_phase(p)
		if shaft:
			world.elevator.build_shaft()
	if prestige >= 0 and p == 3:
		GameState.set_prestige(prestige, extra)
	if auto:
		var err := DevStates.apply(f)
		if not err.is_empty():
			_print(err)
			return
	GameState.comeback = fell
	if fell:
		GameState.objective_seen = false  # étage à découvrir, éteint jusqu'à la sortie de la cabine (Arrival)
	world.player.pick.refresh()  # partie simulée ou progression remise à zéro (phase 3)
	if not world.player.tool in world.player.unlocked_tools():
		world.player.tool = Player.Tool.PICKAXE
		world.player.show_tools(true)
	var surface := Economy.is_surface(f)
	var at := f - 1 if surface else f
	if at > GameState.max_floor:  # nouvel étage : son objectif attend que la porte s'y referme, comme en montant
		GameState.max_floor = at
		GameState.objective_seen = false
	GameState.floor_num = at
	world.build_level(at)  # portes ouvertes par Elevator.intro
	if surface:
		world.elevator.go(f)
	GameState.save_game()
	_print(("Phase %d : montée du %d au 0" % [p, at] if surface else "Phase %d, étage %d" % [p, f])
		+ (", prestige %d" % GameState.prestige if p == 3 and GameState.prestige > 0 else "")
		+ ("^+%d" % GameState.prestige_extra if p == 3 and GameState.prestige_extra > 0 else "")
		+ (" (partie simulée)" if auto else "") + (", tombé du 0" if fell else ""))
