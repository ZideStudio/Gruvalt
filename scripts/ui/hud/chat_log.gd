class_name ChatLog
extends RefCounted
## Journal du chat sur le disque, en clair pour le joueur : un fichier texte par jour (`user://chat/AAAA-MM-JJ.txt`),
## une ligne « [HH:MM:SS] texte » par message ou avis. Borné : un fichier non écrit depuis KEEP_DAYS jours part, et le
## dossier ne dépasse pas MAX_BYTES (les plus vieux jours partent d'abord ; aujourd'hui seul trop gros, on n'écrit
## plus jusqu'au lendemain). Seuls les fichiers à ce format sont touchés. Le fichier du jour reste ouvert, écrit ligne
## à ligne : rien n'est relu en jeu.

const DIR := "user://chat"
const KEEP_DAYS := 30
const MAX_BYTES := 4 * 1024 * 1024
const DAY := 86400

static var _name := RegEx.create_from_string("^\\d{4}-\\d{2}-\\d{2}\\.txt$")

var _file: FileAccess
var _day := ""
var _size := 0  # octets du fichier du jour
var _others := 0  # octets des autres jours gardés
var _full := false


func write(text: String) -> void:
	var day := Time.get_date_string_from_system()
	if day != _day:
		_open(day)
	if _file == null or _full:
		return
	var line := "[%s] %s" % [Time.get_time_string_from_system(), text.replace("\n", " ").replace("\r", " ")]
	var bytes := line.to_utf8_buffer().size() + 1
	if _size + bytes + _others > MAX_BYTES:
		_prune(MAX_BYTES - _size - bytes)
		if _size + bytes + _others > MAX_BYTES:
			_full = true
			return
	_file.store_line(line)
	_file.flush()  # lisible tout de suite, même si le jeu s'arrête net
	_size += bytes


func _open(day: String) -> void:
	_day = day
	_full = false
	_file = null
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := DIR.path_join(day + ".txt")
	_file = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if _file == null:
		return
	_file.seek_end()
	_size = _file.get_length()
	_prune(MAX_BYTES - _size)


## Retire les jours trop vieux, puis les plus anciens tant que les autres jours dépassent room octets.
func _prune(room: int) -> void:
	var now := Time.get_unix_time_from_system()
	var kept: Array[Array] = []  # [nom, octets], du plus ancien au plus récent
	_others = 0
	var names := DirAccess.get_files_at(DIR)
	names.sort()
	for n in names:
		if n == _day + ".txt" or _name.search(n) == null:
			continue
		var path := DIR.path_join(n)
		if now - FileAccess.get_modified_time(path) > KEEP_DAYS * DAY:
			DirAccess.remove_absolute(path)
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		var bytes := f.get_length() if f else 0
		kept.append([n, bytes])
		_others += bytes
	while _others > maxi(room, 0) and not kept.is_empty():
		var old: Array = kept.pop_front()
		DirAccess.remove_absolute(DIR.path_join(old[0]))
		_others -= old[1]
