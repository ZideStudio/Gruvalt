class_name AdminConsole
extends CanvasLayer
## Console admin (mode dev), gardée dans les versions exportées. S'ouvre avec la touche sous Échap (² / `) ou F1 ; les
## commandes sont toujours rappelées en haut. Une commande validée referme la console, et le menu s'il est ouvert
## (sauf `net` seule : l'état du réseau reste affiché pour se lire) ; flèche du haut : la dernière commande revient.

const COMMANDS := "money [n] · floor <étage> [phase : 0, 1…] · pick <palier> · boss · skipboss · event [moves|colors|fill|pressure|targets|dino] [niveau] · skipevent · reset · resetall · tips · net [host|open|close|invite [nom]|join|leave|ping|say <texte>]"

var world: MineFloor
var panel := PanelContainer.new()
var output := Label.new()
var input := LineEdit.new()
var _lines := PackedStringArray()
var _last := ""  # dernière commande validée


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS  # utilisable depuis le menu, partie en pause
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.visible = false
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var help := Label.new()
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
	if not e.is_action_pressed("console"):
		return
	get_viewport().set_input_as_handled()
	_show(not panel.visible)


func _show(on: bool) -> void:
	panel.visible = on
	world.player.locked = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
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
	if args[0] == "net" and args.size() == 1:
		return  # l'état du réseau reste affiché, pour se lire
	if world.menu.is_open:
		world.menu.close()
	_show(false)


func _command(args: PackedStringArray) -> void:
	var has_n := args.size() > 1
	var n := args[1].to_float() if has_n else 0.0
	var d := Economy.data
	match args[0]:
		"money":
			GameState.money += n if has_n else 1000.0
			_print("Argent : %d $" % int(GameState.money))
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
		"event":  # event [type] [niveau] : au hasard et au niveau de l'étage par défaut
			var kind := ""
			var level := maxi(Economy.event_level(GameState.floor_num), 1)
			for a in args.slice(1):
				if a.is_valid_int():
					level = a.to_int()
				else:
					kind = a
			var err := world.events.start(kind, level)
			_print(err if not err.is_empty() else "Événement %s, niveau %d" % [world.events.last, clampi(level, 1, 3)])
		"reset":
			GameState.reset()
			world.restart()
			_print("Sauvegarde réinitialisée")
		"resetall":
			GameState.reset()
			Settings.reset()
			world.restart()
			_print("Sauvegarde et paramètres réinitialisés")
		"floor":  # floor <étage> [phase, la première étant 0]
			_floor(int(n), int(args[2]) + 1 if args.size() > 2 else GameState.phase)
		"skipboss":
			var boss := world.level.get_children().filter(func(c): return c is BossEvent)
			_print("Boss battu" if not boss.is_empty() and boss[0].skip() else "Pas de boss en cours")
		"skipevent":
			_print("Événement gagné" if world.events.skip() else "Pas d'événement en cours")
		"net":
			_net(args)
		"tips":
			Settings.data.erase("tips")
			Settings.save()
			_print("Astuces remises à zéro")
		_:
			_print("Commande inconnue : " + args[0])


## net [host|open|close|invite [nom]|join|leave|ping|say <texte>] : le groupe (multijoueur) sans son menu.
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
			_print("Ouvert aux amis" if Net.is_open() else "Sur invitation (hôte seulement)")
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
		"say":
			if not Net.say(rest):
				_print("Message refusé (vide, trop rapide ou hors groupe)")
		_:
			_print("net [host|open|close|invite [nom]|join|leave|ping|say <texte>]")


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
	lines.append("Groupe %d · %s · hôte : %s" % [Net.link.lobby, "ouvert aux amis" if Net.is_open() else "sur invitation",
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


## On monte à l'étage f de la phase p en ascenseur, depuis celui du dessous (le 0 compris : sa porte qui force, puis
## la chute) ; au premier étage d'une phase, directement.
func _floor(f: int, p: int) -> void:
	if not Economy.has_phase(p):
		_print("Pas de phase %d" % (p - 1))
		return
	for c in world.elevator.get_children():
		if c is ElevatorCrash:  # chute en cours
			c.free()
	if p != GameState.phase:
		GameState.start_phase(p)
		GameState.comeback = false
		world.elevator.build_shaft()
	var low := int(Economy.data.floor_min)
	var top := int(Economy.data.last_floor) + (1 if Economy.has_phase(p + 1) else 0)
	if f < low or f > top:
		_print("Phase %d : étages %d à %d" % [p - 1, low, top])
		return
	var from := maxi(f - 1, low)
	GameState.floor_num = from
	GameState.max_floor = maxi(GameState.max_floor, from)
	world.build_level(from)
	if f > from:
		world.elevator.go(f)
	_print("Phase %d : montée du %d au %d" % [p - 1, from, f] if f > from else "Phase %d, étage %d" % [p - 1, f])
