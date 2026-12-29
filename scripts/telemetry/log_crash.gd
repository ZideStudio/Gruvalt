class_name LogCrash
extends RefCounted
## Sessions de logs que le jeu n'a pas fermées (LogSession.ALIVE resté là) : plantage, ou arrêt forcé. Constaté au
## lancement suivant et noté dans les « bugs » de cette session-là, avec la fin du journal de Godot, retrouvé grâce au
## numéro de session que Telemetry y écrit. Le journal passe par LogScrub.

const SILENT := 40.0  # s sans nouvelles ; plus récent : une autre fenêtre du jeu, ou planté à l'instant (revu plus tard)
const JOURNALS := "user://logs"
const HEAD := 1 << 16  # le numéro de session est écrit au tout début du journal (octets lus)
const TAIL := 1 << 15  # sa fin (octets lus)
const LINES := 120
const SIGNS := ["handle_crash", "Program crashed", "crash_handler"]  # trace du gestionnaire de plantage de Godot


static func sweep(current: String) -> void:
	for id: String in LogSession.sessions():
		var mark := LogSession.folder(id).path_join(LogSession.ALIVE)
		if id == current or not FileAccess.file_exists(mark):
			continue
		var last := FileAccess.get_file_as_string(mark).split("|")
		if absf(Time.get_unix_time_from_system() - last[0].to_float()) < SILENT:
			continue
		var tail := _tail(id)
		var crash := SIGNS.any(func(s: String) -> bool: return s in tail)
		LogSession.append(id, "bugs", {"t": last[1].to_float() if last.size() > 1 else 0.0, "k": "crash",
			"how": "crash" if crash else "killed", "at": last[2] if last.size() > 2 else "", "tail": tail})
		DirAccess.remove_absolute(ProjectSettings.globalize_path(mark))


## Dernières lignes du journal de Godot de cette session, "" s'il a déjà été remplacé.
static func _tail(id: String) -> String:
	for file in DirAccess.get_files_at(JOURNALS):
		var f := FileAccess.open(JOURNALS.path_join(file), FileAccess.READ)
		if f == null or not id in f.get_buffer(HEAD).get_string_from_utf8():
			continue
		f.seek(maxi(f.get_length() - TAIL, 0))
		var lines := f.get_buffer(TAIL).get_string_from_utf8().split("\n")
		return LogScrub.clean("\n".join(lines.slice(maxi(lines.size() - LINES, 0))))
	return ""
