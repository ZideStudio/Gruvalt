class_name LinuxSteam
extends RefCounted
## Steam empaqueté sous Linux. Natif (paquets des distributions, installeur de Valve, SteamOS) : rien à faire, l'API
## Steam le trouve par ~/.steam. Snap : nos numéros de processus sont les siens, mais son ~/.steam est rangé dans son
## propre dossier personnel ; l'API Steam y regarde le temps de s'initialiser (`snap_home`).
## Flatpak : son client vit dans un bac à sable, avec son propre ~/.steam (dans
## ~/.var/app/com.valvesoftware.Steam) et ses propres numéros de processus. Lancé hors de ce bac, le jeu ne trouve pas
## Steam, et Steam, qui suit les processus de ses jeux, ne verrait pas le nôtre. On relance donc le jeu dans le bac à
## sable de Steam, en partageant ses numéros de processus (`flatpak run --parent-pid --parent-share-pids`, ce que fait
## le portail de Flatpak pour les jeux que Steam lance), avec le dossier du jeu et celui des sauvegardes ouverts. Le jeu
## relancé dépose un témoin : la copie d'origine se ferme alors ; si la relance échoue, elle continue en solo.

const APP := "com.valvesoftware.Steam"
const SNAP_HOMES := ["snap/steam/common", "snap/steam/current"]  ## dossiers personnels de Steam Snap, sous ~
const FLAG := "GRUVALT_FLATPAK_STEAM"  ## posé sur le jeu relancé : il dépose le témoin
const OFF := "--no-flatpak-steam"  ## argument utilisateur (après --) : pas de relance
const WAIT := 30.0  ## secondes laissées au jeu relancé pour se signaler

var pid := -1  ## processus flatpak du jeu relancé
var note := ""  ## pour la console `net`
var _t := 0.0
var _done := false


## Dossier personnel où chercher Steam Snap, s'il tourne et que Steam natif ne tourne pas ; "" : le vrai.
static func snap_home(steam: Object) -> String:
	var home := OS.get_environment("HOME")
	if OS.get_name() != "Linux" or bool(steam.isSteamRunning()):
		return ""
	for sub in SNAP_HOMES:
		if FileAccess.file_exists(home.path_join(sub).path_join(".steam/steam.pid")):
			return home.path_join(sub)
	return ""


## Steam Flatpak : relance dans le bac à sable de Steam si Steam n'y est visible que par là ; null si rien à faire ou impossible.
static func relaunch() -> LinuxSteam:
	if OS.get_name() != "Linux" or OS.has_feature("editor") or OFF in OS.get_cmdline_user_args():
		return null
	if FileAccess.file_exists("/.flatpak-info") or not Engine.has_singleton("Steam"):
		return null  # déjà dans un bac à sable (lancé par Steam Flatpak ou déjà relancé), ou pas de GodotSteam
	if not DirAccess.dir_exists_absolute(OS.get_environment("HOME").path_join(".var/app").path_join(APP)):
		return null
	if bool(Engine.get_singleton("Steam").isSteamRunning()):
		return null  # Steam natif
	var out := []
	if OS.execute("flatpak", ["ps", "--columns=child-pid,application"], out) != 0 or out.is_empty():
		return null
	var parent := steam_pid(str(out[0]))
	if parent <= 0:
		return null  # Steam Flatpak fermé : « lance Steam, puis relance le jeu »
	var exe := OS.get_executable_path()
	var data := OS.get_user_data_dir()
	if ":" in exe or ":" in data:
		return null  # flatpak lirait la suite comme des options d'accès
	DirAccess.remove_absolute(mark())
	var args := command(parent, exe, data, OS.get_data_dir())
	args.append_array(OS.get_cmdline_args())
	if not OS.get_cmdline_user_args().is_empty():
		args.append("--")
		args.append_array(OS.get_cmdline_user_args())
	var f := LinuxSteam.new()
	f.pid = OS.create_process("flatpak", args)
	print("Steam Flatpak : relance dans son bac à sable (flatpak %s)" % " ".join(args))
	if f.pid <= 0:
		return null
	return f


## Processus de Steam dans la sortie de `flatpak ps --columns=child-pid,application`.
static func steam_pid(listing: String) -> int:
	for line in listing.split("\n", false):
		var f := line.replace("\t", " ").split(" ", false)
		if f.size() >= 2 and f[f.size() - 1] == APP and f[0].is_valid_int():
			return int(f[0])
	return 0


## Arguments de `flatpak` : `env` pose nos variables juste avant le jeu, quoi que Flatpak définisse lui-même
## (XDG_DATA_HOME : les mêmes sauvegardes que hors du bac à sable).
static func command(parent: int, exe: String, data: String, data_home: String) -> PackedStringArray:
	return PackedStringArray(["run", "--parent-pid=%d" % parent, "--parent-share-pids",
			"--filesystem=%s:ro" % exe.get_base_dir(), "--filesystem=%s:create" % data, "--command=env", APP,
			"XDG_DATA_HOME=" + data_home, FLAG + "=1", exe])


static func mark() -> String:
	return OS.get_user_data_dir().path_join(".flatpak_steam")


## Dans le jeu relancé : témoin pour la copie d'origine, qui peut se fermer.
static func confirm() -> void:
	if OS.get_environment(FLAG) == "1":
		FileAccess.open(mark(), FileAccess.WRITE)


## Copie d'origine effacée le temps de la relance : réduite, sans rendu ni son, pour qu'une seule copie se voie et
## s'entende. Deux fenêtres plein écran et deux sorties audio en une seconde font planter le partage d'écran de
## Discord Flatpak sous Wayland (PipeWire). Rendue telle quelle si la relance échoue.
static func quiet(on: bool) -> void:
	RenderingServer.render_loop_enabled = not on
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		AudioServer.set_bus_volume_db(0, -80.0)  # pas la sourdine : le focus la recalcule (Settings._mute)
		AudioServer.set_bus_mute(0, true)
	else:
		DisplayServer.window_set_mode(Settings.WINDOW_MODES[Settings.window()])
		Settings.apply()  # volume, sourdine, images par seconde


## Vrai tant que la relance est en cours (le jeu relancé signalé, on se ferme) ; faux : ratée, on reste.
func tick(delta: float) -> bool:
	if _done:
		return true
	if FileAccess.file_exists(mark()):
		DirAccess.remove_absolute(mark())
		_done = true
		Engine.get_main_loop().quit()
		return true
	_t += delta
	var alive := OS.is_process_running(pid)
	if alive and _t < WAIT:
		return true
	if alive:
		OS.kill(pid)
	note = "relance dans le bac à sable de Steam Flatpak ratée (%s)" % ("trop lente" if alive else "flatpak a échoué")
	return false
