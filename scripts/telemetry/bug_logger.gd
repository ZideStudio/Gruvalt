class_name BugLogger
extends Logger
## Erreurs et avertissements du moteur, des scripts et des shaders, pour les logs d'analyse (Telemetry). Chacun est
## noté une fois avec sa pile d'appels, puis seulement compté. Godot peut appeler d'un autre fil d'exécution, et au
## milieu d'une erreur : ici on ne fait que ranger, Telemetry écrit à l'image suivante.

const MOST := 200  # erreurs différentes par session
const TEXT := 600  # caractères gardés d'un message
const FRAMES := 12  # appels gardés d'une pile
const KINDS := ["error", "warning", "script", "shader"]  # Logger.ErrorType

var fresh := false  ## des erreurs jamais vues attendent (lu sans verrou, à chaque image)
var _lock := Mutex.new()
var _new: Array[Dictionary] = []
var _seen := {}  # où -> [numéro, nombre, nombre déjà écrit]


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool,
		type: int, stacks: Array[ScriptBacktrace]) -> void:
	var stack := PackedStringArray()
	for s in stacks:
		for i in mini(s.get_frame_count(), FRAMES - stack.size()):
			stack.append("%s:%d %s" % [s.get_frame_file(i), s.get_frame_line(i), s.get_frame_function(i)])
	var at := "%s:%d" % [file, line]
	var key := at + (stack[0] if not stack.is_empty() else "")
	_lock.lock()
	if _seen.has(key):
		_seen[key][1] += 1
	elif _seen.size() < MOST:
		_seen[key] = [_seen.size() + 1, 1, 1]
		_new.append({"id": _seen.size(), "type": KINDS[type] if type < KINDS.size() else str(type),
			"text": (rationale if not rationale.is_empty() else code).left(TEXT), "at": at + " " + function, "stack": stack})
		fresh = true
	_lock.unlock()


## Erreurs jamais vues depuis le dernier appel.
func take() -> Array[Dictionary]:
	_lock.lock()
	var out := _new
	_new = []
	fresh = false
	_lock.unlock()
	return out


## Celles qui se sont répétées depuis le dernier appel : numéro -> nombre total.
func again() -> Dictionary:
	var out := {}
	_lock.lock()
	for k in _seen:
		if _seen[k][1] > _seen[k][2]:
			_seen[k][2] = _seen[k][1]
			out[str(_seen[k][0])] = _seen[k][1]
	_lock.unlock()
	return out
