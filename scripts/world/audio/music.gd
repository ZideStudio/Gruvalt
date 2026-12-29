class_name Music
extends Node
## Musique (sounds/music) : morceaux au hasard, à la suite, dès que le joueur sort de la cabine sur un étage ; elle
## s'efface au départ de l'ascenseur. Pendant un boss (boss, mis par BossTrial), un morceau de sounds/boss ; pendant un
## bonus (bonus, mis par BonusShow), un de sounds/bonus, en fondu court (dossier vide : ceux des boss) ; pendant
## une épreuve (trial, mise par RoomTrial), le sien (sounds/trial/<épreuve>), en boucle sans coupure (WAV), puis un
## silence (hush) le temps du jingle de fin. sounds/trial/spare : morceaux en réserve. Fondus d'entrée et de sortie,
## courts autour d'une épreuve ; volume du paramètre « musique ». Les morceaux se chargent en tâche de fond (plusieurs Mo).
## Dans la cabine, elle s'étouffe (bus « Music » : volume baissé et passe-bas), comme entendue à travers les parois.
## Coupée pendant le tutoriel. Rien en headless (voir Sfx). Chaque morceau a son gain (data/music_levels.json, écrit
## par tools/music_levels.py) : toutes au même volume perçu. Une épreuve sans morceau à elle reprend celui d'une autre
## (ALIASES). Morceau final (epic : la version électro d'Écho) : joué une fois, avant tout le reste (boss, silence du
## jingle), puis la musique habituelle revient ; la prochaine épreuve l'efface en fondu. silent : une épreuve sans musique de fond (Écho : le piano seul).

const FADE_IN := 3.0
const FADE_OUT := 1.5
const FADE_TRIAL := 0.4  # fondus autour d'une épreuve
const TRIAL_DIR := "res://sounds/trial/"
const SILENT := -50.0  # dB : début et fin des fondus
const DIRS := {"room": "res://sounds/music/", "boss": "res://sounds/boss/", "bonus": "res://sounds/bonus/"}
const BUS := "Music"
const MUFFLED_HZ := 500.0  # coupure du passe-bas, joueur dans la cabine
const MUFFLED_DB := -9.0
const MUFFLE_TIME := 0.6  # passage d'un état à l'autre (s)
const LEVELS := "res://data/music_levels.json"
const EPIC_DB := 18.0  # le morceau final passe bien au-dessus des musiques d'ambiance (dans le réglage « musique »),
const EPIC_MAX := 6.0  # jusqu'à ce gain au plus (dB) : le limiteur du bus en rabote les crêtes
## Épreuve -> celle dont elle reprend le morceau, tant que sounds/trial n'en a pas un à son nom.
const ALIASES := {"lasers": "dino", "flight": "dino", "gas": "pressure", "stealth": "pressure",
	"flood": "rain", "sort": "moves", "cube": "targets"}

var w: MineFloor
var boss := false
var bonus := false  # bonus en cours (BonusShow)
var trial := ""  # épreuve en cours ("" : aucun)
var silent := false  # une épreuve sans musique de fond (Écho)
var _epic := ""  # morceau final en attente ou en cours ("" : aucun)
var _set := ""  # morceaux en cours ("" : silence)
var _player: AudioStreamPlayer  # celui qui joue ; l'ancien s'efface de son côté
var _tracks := {}  # jeu -> chemins
var _gains := {}  # chemin -> gain (dB)
var _last := ""
var _pending := ""  # morceau en cours de chargement
var _pending_set := ""
var _in_room := false  # sorti de la cabine depuis la dernière arrivée
var _wait := 0.0
var _quiet := 0.0  # silence imposé restant (s), après une épreuve
var _muffle := 0.0  # 0 : dans la salle, 1 : dans la cabine
var _bus := -1
var _lowpass: AudioEffectLowPassFilter


func _init(world: MineFloor) -> void:
	w = world


func _ready() -> void:
	for k in DIRS:
		var paths := PackedStringArray()
		for file in ResourceLoader.list_directory(DIRS[k]) if DirAccess.dir_exists_absolute(DIRS[k]) else PackedStringArray():
			if file.get_extension() in ["mp3", "ogg", "wav"]:
				paths.append(DIRS[k] + file)
		_tracks[k] = paths
	if _tracks.bonus.is_empty():
		_tracks.bonus = _tracks.boss
	for file in ResourceLoader.list_directory(TRIAL_DIR):
		if file.get_extension() in ["mp3", "ogg", "wav"]:
			_tracks[file.get_basename()] = PackedStringArray([TRIAL_DIR + file])
	for k in ALIASES:
		if not _tracks.has(k) and _tracks.has(ALIASES[k]):
			_tracks[k] = _tracks[ALIASES[k]]
	var levels = JSON.parse_string(FileAccess.get_file_as_string(LEVELS))
	if levels is Dictionary:
		_gains = levels
	Settings.changed.connect(_volume)
	_bus = AudioServer.get_bus_index(BUS)
	if _bus < 0:
		AudioServer.add_bus()
		_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus, BUS)
		AudioServer.set_bus_send(_bus, "Master")
		AudioServer.add_bus_effect(_bus, AudioEffectLowPassFilter.new())
		var limit := AudioEffectHardLimiter.new()  # le morceau final, poussé au-delà de 0 dB, sans saturer
		limit.ceiling_db = -0.5
		AudioServer.add_bus_effect(_bus, limit)
	_lowpass = AudioServer.get_bus_effect(_bus, 0)
	_lowpass.cutoff_hz = 20000.0
	if DisplayServer.get_name() == "headless":
		set_process(false)


## Fermeture : tout s'arrête net, sans quoi le serveur audio retient encore les morceaux en quittant.
func _exit_tree() -> void:
	for c in get_children():
		(c as AudioStreamPlayer).stop()
	if not _pending.is_empty() and ResourceLoader.load_threaded_get_status(_pending) == ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(_pending)


func _process(delta: float) -> void:
	if not _pending.is_empty():
		_poll()
	var inside := 1.0 if w.elevator._player_inside() else 0.0
	if _muffle != inside:
		_muffle = move_toward(_muffle, inside, delta / MUFFLE_TIME)
		_lowpass.cutoff_hz = 20000.0 * pow(MUFFLED_HZ / 20000.0, _muffle)  # pente régulière à l'oreille
		AudioServer.set_bus_volume_db(_bus, MUFFLED_DB * _muffle)
	_quiet -= delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	var e := w.elevator
	var p := w.player
	if e.riding:
		_in_room = false
	elif not _in_room and not e._player_inside() and absf(p.global_position.y - w.level.global_position.y) < 3.0:
		_in_room = true
	var tutorial := GameState.tutorial < Tutorial.STEPS.size()  # musique coupée jusqu'à la fin du tutoriel
	var want := "" if tutorial else "epic" if not _epic.is_empty() else "" if _quiet > 0.0 or silent else trial if _tracks.has(trial) \
			else "boss" if boss else "bonus" if bonus else "room" if _in_room else ""
	if want != _set:
		var quick := _is_trial(_set) or _is_trial(want) or want in ["epic", "bonus"] or _set == "bonus"
		_set = want
		_fade_out(FADE_TRIAL if quick else FADE_OUT)
		if not want.is_empty() and _pending.is_empty():  # un chargement en cours sera relancé par _poll
			_queue()


## Partie en pause : on garde les morceaux en cours (fondus compris), sans rien enchaîner.
func hold(on: bool) -> void:
	for c in get_children():
		c.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT


## Nouvelle manche d'une épreuve, de sec secondes au plus : si le morceau de l'épreuve finirait avant, il reprend
## au début plutôt que de boucler en pleine manche.
func replay(sec: float) -> void:
	if not is_instance_valid(_player) or not _is_trial(_set):
		return
	if _player.get_playback_position() + sec > _player.stream.get_length():
		_player.seek(0.0)


## Morceau final (path) : il part sur-le-champ (chargé d'avance par l'épreuve), plus fort que l'ambiance et sans
## étouffement, une seule fois, et passe avant tout le reste jusqu'à sa fin (pendant un boss, il couvre la face
## suivante), ou jusqu'à la prochaine épreuve, qui l'efface en fondu (stop_epic).
func epic(path: String) -> void:
	_epic = path
	_tracks["epic"] = PackedStringArray([path])
	if not is_processing():  # headless : rien ne sonne
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	_fade_out(FADE_TRIAL)
	_set = "epic"
	_muffle = 0.0
	_lowpass.cutoff_hz = 20000.0
	AudioServer.set_bus_volume_db(_bus, 0.0)
	_start(stream)
	_wait = 0.25


## Morceau final effacé en fondu (une nouvelle épreuve commence) : la musique reprend son cours.
func stop_epic() -> void:
	if _epic.is_empty():
		return
	_epic = ""
	_wait = 0.0


## Silence pendant sec secondes (jingle de fin d'une épreuve).
func hush(sec: float) -> void:
	_quiet = sec
	_wait = 0.0


func _is_trial(s: String) -> bool:
	return not s.is_empty() and not s in DIRS and s != "epic" and _tracks.has(s)


## Volume du lecteur p : celui du paramètre, plus le gain de son morceau.
func _target_db(p: AudioStreamPlayer) -> float:
	var boost := EPIC_DB if not _epic.is_empty() and p.stream.resource_path == _epic else 0.0
	var db := linear_to_db(maxf(float(Settings.get_value("music")), 0.001)) - 6.0 + float(_gains.get(p.stream.resource_path, 0.0))
	return minf(db + boost, EPIC_MAX) if boost > 0.0 else db


func _volume() -> void:
	if is_instance_valid(_player) and not _player.has_meta("fading"):
		_player.volume_db = _target_db(_player)


## Morceau suivant, au hasard (pas deux fois le même de suite).
func _queue() -> void:
	var list: PackedStringArray = _tracks.get(_set, PackedStringArray())
	if list.is_empty():
		return
	var path := list[randi() % list.size()]
	if list.size() > 1:
		while path == _last:
			path = list[randi() % list.size()]
	_last = path
	_pending = path
	_pending_set = _set
	ResourceLoader.load_threaded_request(path)


func _poll() -> void:
	var status := ResourceLoader.load_threaded_get_status(_pending)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var path := _pending
	_pending = ""
	if _set == "epic" and is_instance_valid(_player):  # le morceau final joue déjà : ce chargement-là ne sert plus
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(path)
		return
	if status != ResourceLoader.THREAD_LOAD_LOADED or _pending_set != _set:
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(path)  # chargé pour rien : on le récupère pour libérer la requête
		if not _set.is_empty():
			_queue()
		return
	_start(ResourceLoader.load_threaded_get(path))


func _start(stream: AudioStream) -> void:
	var looped := _is_trial(_set)
	if looped and stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	elif looped:
		stream.set("loop", true)
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = BUS
	p.volume_db = SILENT
	add_child(p)
	p.play()
	p.set_meta("fading", true)
	var t := p.create_tween()
	t.tween_property(p, "volume_db", _target_db(p), FADE_TRIAL if looped or _set in ["epic", "bonus"] else FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(p.remove_meta.bind("fading"))
	p.finished.connect(_on_finished.bind(p))
	_player = p


func _on_finished(p: AudioStreamPlayer) -> void:
	p.queue_free()
	if p == _player:
		_player = null
		if _set == "epic":  # joué une fois : la musique habituelle reprend au prochain tour
			_epic = ""
			_set = ""
			_wait = 0.0
		elif not _set.is_empty():
			_queue()


func _fade_out(time := FADE_OUT) -> void:
	if not is_instance_valid(_player):
		return
	var p := _player
	_player = null
	p.set_meta("fading", true)
	var t := p.create_tween()
	t.tween_property(p, "volume_db", SILENT, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(p.queue_free)
