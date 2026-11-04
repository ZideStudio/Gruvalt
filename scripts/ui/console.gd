class_name AdminConsole
extends CanvasLayer
## Console admin (mode dev), gardée dans les versions exportées. S'ouvre avec la touche sous Échap (² / `) ou F1.
## Dans une version exportée, quitter le mode alpha demande un mot de passe (seule son empreinte est ici) : la DA
## ne doit pas fuiter.

const HELP := "money [n] · floor <n> · pick <palier> · boss · alpha [on|off] [mot de passe] · reset · resetall · help"
const ALPHA_HASH := "ddf3fa065a1b225eda41221d35385d687ba4b8985e8ca6349c57fae2db9d050d"  # SHA-256 du mot de passe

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
			world.player.refresh_pickaxe()
			_print("Pioche : %s" % Economy.pickaxe(GameState.pickaxe).name)
		"alpha":
			var on := args[1] == "on" if has_n and args[1] in ["on", "off"] else not world.look.alpha
			var word: String = args[-1] if args.size() > 1 and not args[-1] in ["on", "off"] else ""
			if not on and not OS.is_debug_build() and word.sha256_text() != ALPHA_HASH:
				_print("Mot de passe requis : alpha off <mot de passe>")
				return
			world.look.set_alpha(on)  # version exportée : jamais enregistré, chaque lancement repart en alpha
			_print("Mode alpha : %s" % ("activé (aplats)" if world.look.alpha else "désactivé (jeu complet)"))
		"boss":
			if not Economy.is_boss(GameState.floor_num):
				_print("Pas de boss à cet étage")
				return
			GameState.bosses.erase(GameState.floor_num)
			world.build_level(GameState.floor_num)
			_print("Boss du %d relancé" % GameState.floor_num)
		"reset":
			GameState.reset()
			world.player.refresh_pickaxe()
			world.build_level(GameState.floor_num)
			_print("Sauvegarde réinitialisée")
		"resetall":
			GameState.reset()
			var alpha := world.look.alpha  # réglage de développement : survit au resetall
			Settings.reset()
			world.look.set_alpha(alpha)
			world.player.refresh_pickaxe()
			world.build_level(GameState.floor_num)
			_print("Sauvegarde et paramètres réinitialisés")
		"help":
			_print(HELP)
		_:
			_print("Commande inconnue : " + args[0])
