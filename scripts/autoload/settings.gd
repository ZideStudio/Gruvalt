extends Node
## Autoload : paramètres du joueur, enregistrés à part (user://settings.json) : ils survivent au reset de la
## partie, seul resetall les efface. Les textes du jeu passent par tr() avec une clé en MAJUSCULES_SNAKE_CASE ; une
## langue = un fichier data/lang/<code>.json (clé -> libellé, "_language" = nom de la langue). Au premier lancement,
## celle du système si le jeu la parle, sinon l'anglais ; elle est alors enregistrée, comme un choix du joueur.

signal changed

const PATH := "user://settings.json"
const DEFAULTS := {
	"language": "en", "sensitivity": 1.0, "invert_x": false, "invert_y": false, "fov": 75, "shake": true, "scroll_tools": true, "left_tools": false,
	"fullscreen": true, "exclusive": false, "vsync": true, "max_fps": 60, "brightness": 1.0, "graphics": 2, "volume": 0.3, "music": 0.5, "background_audio": true, "pause_music": true,
	"sfx_ui": 1.0, "sfx_world": 1.0, "sfx_blocks": 1.0, "sfx_nuggets": 1.0, "sfx_players": 1.0,  # bus des bruitages (AudioBuses)
	"holograms": true, "friends_open": true,  # multijoueur : hologrammes des autres ; nos amis peuvent rejoindre notre partie
	"solo_trials": false,  # multijoueur : nos épreuves restent les nôtres, jamais les épreuves communes du groupe (TrialSync)
	"holo_colors": [],  # couleurs d'hologramme favorites, dans l'ordre (NetColors) : tirée au hasard au premier lancement
	"favorite_friends": [],  # amis favoris (NetGames), identifiants Steam en texte : leur partie rejointe d'abord
	"crosshair": true, "hints": true, "hud": true, "aberration": true, "autosave": 5, "rich_presence": true, "auto_multiplayer": true, "keys": {},
	"tips": [],  # astuces déjà montrées (InfoPanel.tip)
}
const LANG_DIR := "res://data/lang/"
const SPARE := {"emote": [KEY_B, KEY_V, KEY_X, KEY_J]}  ## touches de repli d'une action nouvelle (code)
const REBINDABLE := ["forward", "back", "left", "right", "jump", "crouch", "hit", "alt", "grab", "tool_1", "tool_2", "tool_3", "tool_4", "tool_5", "tool_6", "tool_7", "throw", "inspect", "emote", "inventory", "chat", "toggle_hud", "fullscreen"]
## Mode de la fenêtre, lu par Godot avant de la créer (application/config/project_settings_override) : elle
## s'ouvre directement en plein écran ou agrandie, sans redimensionnement visible au démarrage.
## Modes du menu : fenêtré, plein écran fenêtré (sans bordure, multi-fenêtres), plein écran exclusif.
const WINDOW_MODES := [DisplayServer.WINDOW_MODE_MAXIMIZED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
const WINDOW_CFG := "user://window.cfg"
const REST_FPS := 15  # fenêtre en arrière-plan, menu laissé ouvert : le jeu tourne au ralenti, la machine refroidit

var data := {}
var languages := {}  # code -> nom affiché, d'après les fichiers de data/lang
var forced := {}  # valeurs imposées un temps (cinématique), jamais enregistrées ; un réglage du joueur les lève
var _focused := true  # fenêtre au premier plan ; sinon, le son se coupe si le joueur l'a choisi
var _resting := false  # rien ne bouge à l'écran (MenuIdle)
var _window_mode: int = ProjectSettings.get_setting("display/window/size/mode")  # dernier mode demandé


func _init() -> void:  # avant tout _ready : la toute première partie (GameState, chargé avant) a déjà besoin des textes
	for file in DirAccess.get_files_at(LANG_DIR):
		var words = JSON.parse_string(FileAccess.get_file_as_string(LANG_DIR + file)) if file.ends_with(".json") else null
		if not words is Dictionary:
			continue
		var t := Translation.new()
		t.locale = file.get_basename()
		for k in words:
			if not String(k).begins_with("_"):
				t.add_message(k, words[k])
		TranslationServer.add_translation(t)
		languages[t.locale] = words.get("_language", t.locale)
	if FileAccess.file_exists(PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			data = d
	if data.erase("discord"):  # ancien réglage, coupé par défaut : ignoré, la présence Discord repart activée chez tous
		save()
	if not data.has("language"):
		data.language = _system_language()
		save()
	if HoloPalette.favorites_of(data.get("holo_colors", [])).is_empty():  # première fois : une couleur au hasard, gardée
		data.holo_colors = [randi() % HoloPalette.COUNT]
		save()
	TranslationServer.set_locale(get_value("language"))


func _ready() -> void:
	apply()


## Plein écran (F11 par défaut, réglable) : bascule partout, même devant un écran ou un menu.
func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("fullscreen"):
		set_value("fullscreen", not get_value("fullscreen"))
		get_viewport().set_input_as_handled()


func get_value(key: String) -> Variant:
	return forced[key] if forced.has(key) else data.get(key, DEFAULTS[key])


## Mode de la fenêtre, indice de WINDOW_MODES. Deux réglages : F11 bascule le plein écran en gardant son genre.
func window() -> int:
	return (2 if get_value("exclusive") else 1) if get_value("fullscreen") else 0


func set_window(i: int) -> void:
	data.fullscreen = i > 0
	if i > 0:
		data.exclusive = i == 2
	apply()
	save()


## Réglage du joueur (menu, touche) : enregistré ; il reprend la main sur une valeur imposée.
func set_value(key: String, value: Variant) -> void:
	forced.erase(key)
	data[key] = value
	apply()
	save()


## Impose une valeur sans l'enregistrer, jusqu'au prochain set_value de la clé ; lue à chaque frame par ceux qui
## s'en servent (HUD), sans signal changed.
func force(key: String, value: Variant) -> void:
	forced[key] = value


## Réglage sans effet sur le jeu (amis favoris) : enregistré sans tout réappliquer ni prévenir (le menu ne se refait
## pas sous la souris).
func store(key: String, value: Variant) -> void:
	forced.erase(key)
	data[key] = value
	save()


func save() -> void:
	FileAccess.open(PATH, FileAccess.WRITE).store_string(JSON.stringify(data))


func reset() -> void:
	data = {"language": _system_language(), "holo_colors": get_value("holo_colors"),
		"favorite_friends": get_value("favorite_friends")}
	apply()
	save()


## Langue du système (fr_FR → fr) si le jeu la parle, sinon celle par défaut.
func _system_language() -> String:
	var code := OS.get_locale_language()
	return code if languages.has(code) else String(DEFAULTS.language)


func apply() -> void:
	TranslationServer.set_locale(get_value("language"))
	_cap()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if get_value("vsync") else DisplayServer.VSYNC_DISABLED)
		# Fenêtré = agrandi : remplit l'écran, sans taille imposée. On compare au dernier mode demandé, pas à celui
		# de la fenêtre : pendant la transition vers le plein écran (macOS), elle se dit encore fenêtrée.
		var mode: int = WINDOW_MODES[window()]
		if mode != _window_mode:
			_window_mode = mode
			DisplayServer.window_set_mode(mode)
			var cfg := ConfigFile.new()
			cfg.set_value("display", "window/size/mode", mode)
			cfg.save(WINDOW_CFG)
	var volume: float = get_value("volume")
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	AudioBuses.apply()
	_mute()
	var clash := conflicts()
	for action in REBINDABLE:
		InputMap.action_erase_events(action)
		if not clash.has(action):
			InputMap.action_add_event(action, GameState.input_event(code(action)))
	changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_cap()
		_mute()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_cap()
		_mute()


func _cap() -> void:
	Engine.max_fps = int(get_value("max_fps")) if _focused and not _resting else REST_FPS


## Image au ralenti tant que on est vrai (MenuIdle).
func rest(on: bool) -> void:
	if on != _resting:
		_resting = on
		_cap()


## Son coupé à volume nul, ou fenêtre en arrière-plan quand le paramètre « son en arrière-plan » est désactivé.
func _mute() -> void:
	AudioServer.set_bus_mute(0, float(get_value("volume")) <= 0.0 or (not _focused and not get_value("background_audio")))


## Code lié à l'action : touche physique, ou bouton de souris en négatif (voir GameState.input_event). Une action
## jamais réglée dont la touche par défaut est déjà prise ailleurs prend la première libre de SPARE.
func code(action: String) -> int:
	var keys: Dictionary = get_value("keys")
	if keys.has(action) or not SPARE.has(action):
		return int(keys.get(action, GameState.KEYS[action]))
	var taken := REBINDABLE.filter(func(a): return a != action and not SPARE.has(a)).map(code)
	for k: int in [GameState.KEYS[action]] + SPARE[action]:
		if not k in taken:
			return k
	return GameState.KEYS[action]


## Actions dont la touche est prise ailleurs (autre action, console, F9) : en rouge dans les paramètres et sans effet
## en jeu tant que dure le conflit, plutôt que deux actions à la fois.
func conflicts() -> Dictionary:
	var uses := {GameState.KEYS.console: 1, KEY_F1: 1, GameState.KEYS.debug_reset: 1}
	for action in REBINDABLE:
		uses[code(action)] = uses.get(code(action), 0) + 1
	var out := {}
	for action in REBINDABLE:
		if uses[code(action)] > 1:
			out[action] = true
	return out


## Lie une touche physique ou un bouton de souris (code négatif) à l'action.
func bind(action: String, value: int) -> void:
	var keys: Dictionary = get_value("keys").duplicate()
	keys[action] = value
	set_value("keys", keys)


## Nom de la touche liée à l'action, selon la disposition du clavier (Z sur un AZERTY) ; un bouton de souris dessiné
## rend le jeton « {mouse:n} » (UiKit.rich / flow le changent en icône, IconMouse).
func key_label(action: String) -> String:
	var ev := GameState.input_event(code(action))
	if ev is InputEventKey:
		var key: Key = ev.physical_keycode
		# Les chiffres restent des chiffres : sur un AZERTY ils sont imprimés sur la touche (sinon « & », « é »).
		if DisplayServer.get_name() != "headless" and (key < KEY_0 or key > KEY_9):
			key = DisplayServer.keyboard_get_keycode_from_physical(key)
		return OS.get_keycode_string(key)
	if ev is InputEventMouseButton:
		return "{mouse:%d}" % ev.button_index if ev.button_index in IconMouse.SHOWN else tr("MOUSE_BUTTON") % ev.button_index
	return "?"


## Bouton de souris lié à l'action s'il se dessine (IconMouse), 0 sinon : les textes simples l'affichent en icône.
func mouse_button(action: String) -> int:
	var ev := GameState.input_event(code(action))
	return ev.button_index if ev is InputEventMouseButton and ev.button_index in IconMouse.SHOWN else 0
