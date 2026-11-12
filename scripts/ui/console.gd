class_name AdminConsole
extends CanvasLayer
## Console admin (mode dev), gardée dans les versions exportées. S'ouvre avec la touche sous Échap (² / `) ou F1.

const HELP := "money [n] · floor <n> · pick <palier> · boss · event [moves|colors|fill] [niveau] · reset · resetall · help"

var world: MineFloor
var panel := PanelContainer.new()
var output := Label.new()
var input := LineEdit.new()
var _lines := PackedStringArray()


func _ready() -> void:
	layer = 10
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.visible = false
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	output.add_theme_font_size_override("font_size", UiKit.size(10))
	input.add_theme_font_size_override("font_size", UiKit.size(10))
	input.placeholder_text = "help"
	input.text_submitted.connect(_run)
	box.add_child(output)
	box.add_child(input)
	_print(HELP)


func _input(e: InputEvent) -> void:
	if not e.is_action_pressed("console"):
		return
	get_viewport().set_input_as_handled()
	panel.visible = not panel.visible
	world.player.locked = panel.visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if panel.visible else Input.MOUSE_MODE_CAPTURED
	if panel.visible:
		input.grab_focus()
	else:
		input.release_focus()


func _print(text: String) -> void:
	_lines.append(text)
	if _lines.size() > 6:
		_lines.remove_at(0)
	output.text = "\n".join(_lines)


func _run(text: String) -> void:
	input.clear()
	var args := text.strip_edges().split(" ", false)
	if args.is_empty():
		return
	var has_n := args.size() > 1
	var n := args[1].to_float() if has_n else 0.0
	var d := Economy.data
	match args[0]:
		"money":
			GameState.money += n if has_n else 1000.0
			_print("Argent : %d $" % int(GameState.money))
		"floor":
			GameState.floor_num = clampi(int(n), int(d.floor_min), int(d.last_floor))
			world.build_level(GameState.floor_num)
			_print("Étage %d" % GameState.floor_num)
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
			world.player.pick.refresh()
			world.build_level(GameState.floor_num)
			_print("Sauvegarde réinitialisée")
		"resetall":
			GameState.reset()
			Settings.reset()
			world.player.pick.refresh()
			world.build_level(GameState.floor_num)
			_print("Sauvegarde et paramètres réinitialisés")
		"help":
			_print(HELP)
		_:
			_print("Commande inconnue : " + args[0])
