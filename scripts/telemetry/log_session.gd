class_name LogSession
extends RefCounted
## Dossier d'une session de logs (Telemetry) : trois fichiers de lignes JSON, écrites par blocs compressés puis brouillés
## (pack), et un repère (ALIVE) rafraîchi à chaque écriture, effacé en quittant : s'il reste, le jeu n'a pas été fermé
## proprement (LogCrash). Les fichiers restent ouverts : les rouvrir à chaque bloc ferait repasser l'antivirus. Au-delà de
## QUOTA, les sessions les plus anciennes partent.

const ROOT := "user://beta_logs"
const FILES := ["jeu", "bugs", "perf"]
const EXT := ".glog"
const ALIVE := "en_cours"
const INSTALL := "installation"  # identifiant tiré au hasard : relie les sessions d'une même machine, sans dire laquelle
const MAGIC := "GLG1"  # tête d'un bloc, puis sa taille (4 octets) : la lecture s'y recale après un bloc tronqué
const KEY := "gruvalt-beta"  # XOR : de l'encodage, pas un secret (tools/beta_logs.py)
const QUOTA := 1 << 30  # octets, toutes sessions confondues (1 Go)
const FILE_MAX := 1 << 26  # octets par fichier (64 Mo) : au-delà, il n'écrit plus

var id := ""
var _start := Time.get_ticks_msec()
var _lines := {}  # fichier -> lignes JSON en attente
var _files := {}  # fichier -> FileAccess ouvert
var _task := -1  # écriture en cours


func _init() -> void:
	id = Time.get_datetime_string_from_system().replace("T", "_").replace(":", "-") + "_%04x" % (randi() & 0xffff)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder(id)))
	for f in FILES:
		_lines[f] = PackedStringArray()
		_files[f] = FileAccess.open(folder(id).path_join(f + EXT), FileAccess.WRITE)
	_alive(0.0, "")


static func folder(session: String) -> String:
	return ROOT.path_join(session)


## Temps depuis le début de la session (s).
func now() -> float:
	return snappedf((Time.get_ticks_msec() - _start) / 1000.0, 0.1)


## Ligne de plus dans un fichier ; figée tout de suite : ce que d contient peut changer après.
func add(file: String, kind: String, d := {}) -> void:
	var line := {"t": now(), "k": kind}
	line.merge(d)
	_lines[file].append(JSON.stringify(line, "", false))


## Mesure de performance : une liste plutôt qu'un dictionnaire, cinq fois moins de place.
func row(file: String, values: Array) -> void:
	_lines[file].append(JSON.stringify(values, "", false))


## Écrit ce qui attend, et dit que le jeu tourne encore (place : où en est le joueur) ; only : un seul fichier (erreurs,
## sans attendre le reste). Depuis un autre fil d'exécution : quelques millisecondes, de quoi rater une image.
func flush(place: String, only := "") -> void:
	var due := {}
	for f in FILES:
		if only in ["", f] and not _lines[f].is_empty():
			due[f] = "\n".join(_lines[f]) + "\n"
			_lines[f] = PackedStringArray()
	_wait()
	_task = WorkerThreadPool.add_task(_store.bind(due, now(), place), false, "Logs : écriture")


func _wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1


func _store(due: Dictionary, t: float, place: String) -> void:
	for f in due:
		var w: FileAccess = _files[f]
		if w and w.get_length() < FILE_MAX:
			w.store_buffer(pack(due[f]))
			w.flush()  # chez l'OS : un plantage du jeu ne le perd plus
	_alive(t, place)


## Le jeu tourne encore : heure, temps de session, et où en est le joueur.
func _alive(t: float, place: String) -> void:
	var f := FileAccess.open(folder(id).path_join(ALIVE), FileAccess.WRITE)
	if f:
		f.store_string("%d|%s|%s" % [Time.get_unix_time_from_system(), t, place])


func close() -> void:
	flush("")
	_wait()
	_files.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder(id).path_join(ALIVE)))


static func pack(text: String) -> PackedByteArray:
	var zip := text.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	var key := KEY.to_ascii_buffer()
	for i in zip.size():
		zip[i] = zip[i] ^ key[i % key.size()]
	var out := MAGIC.to_ascii_buffer()
	out.resize(8)
	out.encode_u32(4, zip.size())
	out.append_array(zip)
	return out


## Bloc ajouté après coup à une session finie (plantage constaté au lancement suivant).
static func append(session: String, file: String, line: Dictionary) -> void:
	var f := FileAccess.open(folder(session).path_join(file + EXT), FileAccess.READ_WRITE)
	if f:
		f.seek_end()
		f.store_buffer(pack(JSON.stringify(line, "", false) + "\n"))


## Sessions sur le disque, de la plus ancienne à la plus récente (leur nom commence par leur date).
static func sessions() -> Array:
	var out := Array(DirAccess.get_directories_at(ROOT)).filter(func(d: String) -> bool: return d.left(4).is_valid_int())
	out.sort()
	return out


## Identifiant de l'installation, tiré la première fois.
static func install() -> String:
	var path := ROOT.path_join(INSTALL)
	if FileAccess.file_exists(path):
		return FileAccess.get_file_as_string(path).left(16)
	var tag := "%08x" % (randi() & 0xffffffff)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(tag)
	return tag


## Les plus vieilles sessions partent tant que le tout dépasse most ; seuls nos propres fichiers sont effacés.
static func prune(most := QUOTA) -> void:
	var all := sessions()
	var sizes := all.map(_weight)
	var total: int = sizes.reduce(func(a: int, b: int) -> int: return a + b, 0)
	for i in all.size():
		if total <= most:
			return
		total -= sizes[i]
		var dir := ProjectSettings.globalize_path(folder(all[i]))
		for f in FILES.map(func(n: String) -> String: return n + EXT) + [ALIVE]:
			if FileAccess.file_exists(dir.path_join(f)):
				DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)  # refusé s'il y reste autre chose


static func _weight(session: String) -> int:
	var n := 0
	for f in FILES:
		var r := FileAccess.open(folder(session).path_join(f + EXT), FileAccess.READ)
		n += r.get_length() if r else 0
	return n
