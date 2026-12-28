class_name PianoScore
extends RefCounted
## Partition d'Écho (data/piano_songs.json) : notes en numéros MIDI (do4 = 60), durées en temps, salves par difficulté
## (levels : la fin de chaque salve ; difficulté absente : morceau absent à ce niveau), version électro. Numéros de la
## console (trial echo <niveau> <n>) : les morceaux présents au plus de niveaux d'abord, dans l'ordre du fichier.

const PATH := "res://data/piano_songs.json"
const LOW := 60  # do4 : première touche du clavier
const HIGH := 84  # do6 : dernière
const NAMES := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

static var _data := {}
static var _last := ""  # dernier morceau joué : il ne revient pas tout de suite

var id := ""
var title := ""  # clé de traduction
var composer := ""
var bpm := 120.0
var notes := PackedInt32Array()
var beats := PackedFloat32Array()
var cuts := PackedInt32Array()  # fin de chaque salve, au niveau joué
var level := 1  ## niveau joué : celui du morceau (pick), au plus celui de l'épreuve
var epic := ""  # version électro (res://), "" : aucune


static func _load() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {"songs": [], "fail": {}}
	return _data


## « D#5 » -> 75.
static func midi(name: String) -> int:
	var n: int = NAMES[name[0]]
	var i := 1
	while name[i] == "#" or name[i] == "b":
		n += 1 if name[i] == "#" else -1
		i += 1
	return n + 12 * (name.substr(i).to_int() + 1)


## Morceaux dans l'ordre des numéros de la console : présents au plus de niveaux d'abord, puis l'ordre du fichier.
static func numbered() -> Array:
	var songs: Array = _load().get("songs", [])
	var order := range(songs.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var na: int = songs[a].get("levels", {}).size()
		var nb: int = songs[b].get("levels", {}).size()
		return na > nb or (na == nb and a < b))
	return order.map(func(i: int) -> Dictionary: return songs[i])


static func _at(d: Dictionary, level: int) -> bool:
	return (d.get("levels", {}) as Dictionary).has(str(level))


## Morceau d'une épreuve de niveau level : le numéro song de la console ; sinon, avec une graine commune (shared >= 0 :
## en groupe), le même pour tous, parmi ceux de tous les niveaux ; sinon le morceau à rejouer (replay : raté, jamais
## réussi) ; sinon au hasard parmi ceux du niveau, jamais le dernier joué s'il y a le choix. Joué au niveau du morceau
## avant celui de l'épreuve (mastery, Journal.songs : plus haut niveau réussi) : jamais réussi, le 1 ; puis un cran
## au-dessus de son meilleur, au plus level ; la console impose level.
static func pick(level: int, shared := -1, song := 0, replay := "", mastery := {}) -> PianoScore:
	var songs := numbered()
	var here := songs.filter(func(d: Dictionary) -> bool: return _at(d, level))
	if here.is_empty():
		here = songs
	var again := songs.filter(func(d: Dictionary) -> bool: return not replay.is_empty() and d.get("id", "") == replay)
	var d: Dictionary
	var forced := song >= 1 and song <= songs.size() and _at(songs[song - 1], level)
	if forced:
		d = songs[song - 1]
	elif shared >= 0:  # épreuve commune : le même morceau chez tous, avant celui à rejouer
		var everywhere := songs.filter(func(s: Dictionary) -> bool: return s.get("levels", {}).size() >= 3)
		if everywhere.is_empty():
			everywhere = here
		d = everywhere[shared % everywhere.size()]
	elif not again.is_empty():
		d = again[0]
	else:
		var fresh := here.filter(func(s: Dictionary) -> bool: return s.get("id", "") != _last)
		d = (fresh if not fresh.is_empty() else here).pick_random()
	_last = d.get("id", "")
	var want := level if forced else mini(level, int(mastery.get(d.get("id", ""), 0)) + 1)
	return _from(d, _near(d, want))


## Niveau du morceau le plus proche de level (le morceau à rejouer peut manquer à celui de l'épreuve), le plus facile
## à égalité.
static func _near(d: Dictionary, level: int) -> int:
	if _at(d, level):
		return level
	var best := -1
	for k in d.get("levels", {}):
		var l := int(k)
		if best < 0 or absi(l - level) < absi(best - level) or (absi(l - level) == absi(best - level) and l < best):
			best = l
	return best if best >= 0 else level


## Ce qui empêche de jouer le morceau song au niveau level (console), ou "".
static func missing(song: int, level: int) -> String:
	var songs := numbered()
	if song >= 1 and song <= songs.size() and _at(songs[song - 1], level):
		return ""
	var here := PackedStringArray()
	for i in songs.size():
		if _at(songs[i], level):
			here.append("%d %s" % [i + 1, songs[i].get("id", "")])
	return "Morceau %d absent au niveau %d (%s)" % [song, level, ", ".join(here)]


static func _from(d: Dictionary, level := 1) -> PianoScore:
	var s := PianoScore.new()
	s.id = d.get("id", "")
	s.title = d.get("title", "")
	s.composer = d.get("composer", "")
	s.bpm = float(d.get("bpm", 120.0))
	for n in String(d.get("notes", "")).split(" ", false):
		s.notes.append(clampi(midi(n), LOW, HIGH))
	for b in d.get("beats", []):
		s.beats.append(float(b))
	s.level = level
	var levels: Dictionary = d.get("levels", {})
	for c in levels.get(str(level), [s.notes.size()]):
		s.cuts.append(mini(int(c), s.notes.size()))
	s.epic = d.get("epic", "")
	return s


## La marche funèbre de l'échec.
static func fail() -> PianoScore:
	return _from(_load().get("fail", {}))


## Étapes de l'épreuve (notes de x compris à y exclu) : les salves deux par deux, chacune puis les deux ; après chaque
## paire suivante (ou la salve restée seule), tout depuis le début. 2 salves : A, B, AB ; 3 : A, B, AB, C, ABC ;
## 4 : A, B, AB, C, D, CD, ABCD.
func stages() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var k := 0
	while k < cuts.size():
		var a := 0 if k == 0 else cuts[k - 1]
		if k + 1 < cuts.size():
			out.append(Vector2i(a, cuts[k]))
			out.append(Vector2i(cuts[k], cuts[k + 1]))
			out.append(Vector2i(a, cuts[k + 1]))
			k += 2
		else:
			out.append(Vector2i(a, cuts[k]))
			k += 1
		if a > 0:
			out.append(Vector2i(0, cuts[k - 1]))
	return out


## Durée de la note i (s), au tempo relatif tempo.
func seconds(i: int, tempo := 1.0) -> float:
	return beats[mini(i, beats.size() - 1)] * 60.0 / (bpm * tempo)
