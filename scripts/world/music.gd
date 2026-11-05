class_name Music
extends Node
## Musique (sounds/music) : morceaux au hasard, à la suite, dès que le joueur sort de la cabine sur un étage ; elle
## s'efface au départ de l'ascenseur. Pendant un boss (boss, mis par BossEvent), un morceau de sounds/boss. Fondus
## d'entrée et de sortie ; volume du paramètre « musique ». Les morceaux se chargent en tâche de fond (plusieurs Mo).
## Dans la cabine, elle s'étouffe (bus « Music » : volume baissé et passe-bas), comme entendue à travers les parois.
## Coupée pendant le tutoriel. Rien en headless (voir Sfx).

const FADE_IN := 3.0
const FADE_OUT := 1.5
const SILENT := -50.0  # dB : début et fin des fondus
const DIRS := {"room": "res://sounds/music/", "boss": "res://sounds/boss/"}
const BUS := "Music"
const MUFFLED_HZ := 500.0  # coupure du passe-bas, joueur dans la cabine
const MUFFLED_DB := -9.0
const MUFFLE_TIME := 0.6  # passage d'un état à l'autre (s)

var w: MineFloor
var boss := false
var _set := ""  # morceaux en cours ("" : silence)
var _player: AudioStreamPlayer  # celui qui joue ; l'ancien s'efface de son côté
var _tracks := {}  # jeu -> chemins
var _last := ""
var _pending := ""  # morceau en cours de chargement
var _pending_set := ""
var _in_room := false  # sorti de la cabine depuis la dernière arrivée
var _wait := 0.0
var _muffle := 0.0  # 0 : dans la salle, 1 : dans la cabine
var _bus := -1
var _lowpass: AudioEffectLowPassFilter


func _init(world: MineFloor) -> void:
	w = world


func _ready() -> void:
	for k in DIRS:
		var paths := PackedStringArray()
		for file in ResourceLoader.list_directory(DIRS[k]):
			if file.get_extension() in ["mp3", "ogg", "wav"]:
				paths.append(DIRS[k] + file)
		_tracks[k] = paths
	Settings.changed.connect(_volume)
	_bus = AudioServer.get_bus_index(BUS)
	if _bus < 0:
		AudioServer.add_bus()
		_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus, BUS)
		AudioServer.set_bus_send(_bus, "Master")
		AudioServer.add_bus_effect(_bus, AudioEffectLowPassFilter.new())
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
	var want := "" if tutorial else "boss" if boss else "room" if _in_room else ""
	if want != _set:
		_set = want
		_fade_out()
		if not want.is_empty() and _pending.is_empty():  # un chargement en cours sera relancé par _poll
			_queue()


func _target_db() -> float:
	return linear_to_db(maxf(float(Settings.get_value("music")), 0.001)) - 6.0


func _volume() -> void:
	if is_instance_valid(_player) and not _player.has_meta("fading"):
		_player.volume_db = _target_db()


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
	if status != ResourceLoader.THREAD_LOAD_LOADED or _pending_set != _set:
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(path)  # chargé pour rien : on le récupère pour libérer la requête
		if not _set.is_empty():
			_queue()
		return
	_start(ResourceLoader.load_threaded_get(path))


func _start(stream: AudioStream) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = BUS
	p.volume_db = SILENT
	add_child(p)
	p.play()
	p.set_meta("fading", true)
	var t := p.create_tween()
	t.tween_property(p, "volume_db", _target_db(), FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(p.remove_meta.bind("fading"))
	p.finished.connect(_on_finished.bind(p))
	_player = p


func _on_finished(p: AudioStreamPlayer) -> void:
	p.queue_free()
	if p == _player:
		_player = null
		if not _set.is_empty():
			_queue()


func _fade_out() -> void:
	if not is_instance_valid(_player):
		return
	var p := _player
	_player = null
	p.set_meta("fading", true)
	var t := p.create_tween()
	t.tween_property(p, "volume_db", SILENT, FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(p.queue_free)
