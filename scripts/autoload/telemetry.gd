extends Node
## Autoload : logs d'analyse de la démo et de la bêta fermée (Edition), que les testeurs renvoient eux-mêmes : ce qu'ils
## font (« jeu »), les erreurs et les plantages (« bugs »), les performances (« perf »). Un dossier par session dans
## user://beta_logs (LogSession) ; rien ne part tout seul, rien ne tourne en jeu complet. Format des lignes :
## scripts/telemetry/CLAUDE.md ; lecture : tools/beta_logs.py. Le jeu prévient par note (un fait, à son heure) et tally
## (petits faits, additionnés) ; ce qui se lit sans prévenir est observé par WorldWatch (nœud de MineFloor). Jamais de
## pseudo, d'identifiant Steam, de nom de sauvegarde ni de message ; tout texte libre passe par LogScrub.

signal opened  ## nouvelle session
signal closing  ## session sur le point de se fermer : dernières lignes

const VERSION := 1  # du format
const FLUSH := 15.0  # s entre deux écritures : ce qu'un plantage fait perdre au plus
const TALLY := 10.0  # s de petits faits additionnés dans une ligne
## Recherche des sessions plantées (LogCrash), s après le départ : le temps que Steam donne le pseudo à effacer, puis une
## seconde fois, pour celle qui venait de planter à l'instant.
const SWEEPS := [3.0, 60.0]
## Réglages notés : jamais ceux qui nomment quelqu'un (favorite_friends).
const SETTINGS := ["language", "sensitivity", "invert_x", "invert_y", "fov", "shake", "scroll_tools", "left_tools",
	"fullscreen", "exclusive", "vsync", "max_fps", "brightness", "graphics", "volume", "music", "crosshair", "hints", "hud",
	"aberration", "autosave", "rich_presence", "holograms", "friends_open", "solo_trials", "auto_multiplayer", "keys"]

var on := false
var place := ""  ## où en est le joueur (WorldWatch), joint aux erreurs et aux mesures : « 2:-23 trial:fill »
var perf: PerfProbe
var _session: LogSession
var _bugs: BugLogger
var _edition := ""
var _counts := {}  # tally en cours
var _settings := {}
var _flush := 0.0
var _sum := 0.0
var _sweeps := []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	Settings.changed.connect(_on_settings)
	check()


func _exit_tree() -> void:
	_stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and on:
		_write()


## L'édition a pu changer (console) : une session par édition, aucune en jeu complet.
func check() -> void:
	if Edition.mode() == _edition:
		return
	_stop()
	_edition = Edition.mode()
	if Edition.limited():
		_start()


func _start() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LogSession.ROOT))
	LogSession.prune()
	_session = LogSession.new()
	printerr("Logs d'analyse, session ", _session.id)  # retrouve le journal de Godot après un plantage (LogCrash)
	_sweeps = SWEEPS.duplicate()
	_bugs = BugLogger.new()
	OS.add_logger(_bugs)
	perf = PerfProbe.new(_session, get_tree().root)
	_settings = _read_settings()
	var head := {"v": VERSION, "id": _session.id, "install": LogSession.install(), "edition": _edition,
		"forced": Edition.BUILT != _edition, "dev": DevFile.unlocked, "game": ProjectSettings.get_setting("application/config/version"),
		"debug": OS.is_debug_build(), "date": Time.get_datetime_string_from_system()}
	for f: String in LogSession.FILES:
		_session.add(f, "session", head)
	_session.add("jeu", "settings", _settings)
	_session.add("perf", "cols", {"cols": PerfProbe.COLS})
	_session.flush("")
	on = true
	set_process(true)
	opened.emit()


func _stop() -> void:
	if not on:
		return
	closing.emit()
	note("quit")
	_write()
	on = false
	set_process(false)
	OS.remove_logger(_bugs)
	_bugs = null
	perf.stop()
	perf = null
	_session.close()
	_session = null


## Un fait du jeu, à son heure.
func note(kind: String, d := {}) -> void:
	if on:
		_session.add("jeu", kind, d)


## Petit fait, additionné aux autres du même genre jusqu'à la prochaine ligne (Journal.record).
func tally(what: String, detail := "", n := 1.0) -> void:
	if on:
		var k := what if detail.is_empty() else what + ":" + detail
		_counts[k] = _counts.get(k, 0.0) + n


## Petits faits additionnés jusqu'ici, écrits maintenant (l'étage change).
func total() -> void:
	_sum = 0.0
	if not on or _counts.is_empty():
		return
	for k in _counts:
		var n: float = _counts[k]
		_counts[k] = int(n) if n == floorf(n) else snappedf(n, 0.01)
	note("tally", {"n": _counts})
	_counts = {}


func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.01)
	perf.frame(place)
	if _bugs.fresh:
		for b in _bugs.take():
			b.text = LogScrub.clean(b.text)
			b.stack = Array(b.stack).map(LogScrub.paths)
			b["place"] = place
			_session.add("bugs", "bug", b)
		_session.flush(place, "bugs")
	_sum += dt
	if _sum >= TALLY:
		total()
	_flush += dt
	if _flush >= FLUSH:
		_write()
	if not _sweeps.is_empty() and _session.now() >= _sweeps[0]:
		_sweeps.pop_front()
		LogCrash.sweep(_session.id)


func _write() -> void:
	_flush = 0.0
	total()
	var again := _bugs.again()
	if not again.is_empty():
		_session.add("bugs", "again", {"n": again})
	_session.flush(place)


## Dossier des logs, à jour, ouvert dans l'explorateur de fichiers (Paramètres › Général).
func open_folder() -> void:
	if on:
		_write()
	OS.shell_open(ProjectSettings.globalize_path(LogSession.ROOT))


func _read_settings() -> Dictionary:
	var out := {}
	for k: String in SETTINGS:
		out[k] = Settings.get_value(k)
	return out.duplicate(true)


func _on_settings() -> void:
	if not on:
		return
	var now := _read_settings()
	var diff := {}
	for k in now:
		if now[k] != _settings[k]:
			diff[k] = now[k]
	_settings = now
	if not diff.is_empty():
		note("settings", diff)
