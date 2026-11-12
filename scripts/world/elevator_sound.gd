class_name ElevatorSound
extends Node3D
## Sons de l'ascenseur (Elevator), au plafond de la cabine : musique d'attente en boucle pendant les trajets,
## carillon d'arrivée EARLY secondes avant l'arrêt, bruit des portes qui s'ouvrent. La musique baisse avec le carillon
## (on entend les deux un moment), s'arrête quand les portes s'ouvrent, et reprend si elles restent coincées.

const EARLY := 1.0  # avance du carillon sur l'arrivée (s)
const DIP := -16.0  # dB sous son volume : la musique pendant le carillon
const DIP_TIME := 3.0
const OUT_TIME := 0.8

var e: Elevator
var _music := AudioStreamPlayer3D.new()
var _chimed := true
var _tween: Tween
var _mute := DisplayServer.get_name() == "headless"  # voir Sfx


func _init(elevator: Elevator) -> void:
	e = elevator


func _ready() -> void:
	position.y = Elevator.HALF.y - 0.25
	var stream: AudioStreamMP3 = load("res://sounds/elevator_music.mp3")
	stream.loop = true
	_music.stream = stream
	_music.unit_size = 4.0
	add_child(_music)


## Partie en pause : la musique d'attente continue (rien ici ne tourne en process).
func hold(on: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT


func _db() -> float:
	return linear_to_db(maxf(float(Settings.get_value("music")), 0.001)) - 8.0


## Départ : la musique d'attente arrive en fondu (ou continue, si elle n'avait pas fini de s'éteindre).
func ride() -> void:
	_chimed = false
	_fade(_db(), 1.5, true)


## À chaque frame du trajet, avec le temps qui reste : le carillon sonne EARLY secondes avant l'arrivée.
func tick(left: float) -> void:
	if not _chimed and left <= EARLY:
		_chimed = true
		e.world.sfx.at("bell", global_position, -4.0)
		_fade(_db() + DIP, DIP_TIME)


func opened() -> void:
	e.world.sfx.at("doors", e.cabin.global_position + Vector3(0, 1.2, Elevator.HALF.z), -12.0, 0.05)
	if _music.playing:
		_fade(-60.0, OUT_TIME, false, true)


## Chute (ElevatorCrash) : la musique d'attente se coupe net.
func cut() -> void:
	if _music.playing:
		_fade(-60.0, 0.3, false, true)


## Portes coincées à l'arrivée : la musique reprend, jusqu'à ce qu'elles s'ouvrent.
func stuck() -> void:
	if _music.playing:
		_fade(_db(), 1.5)


func _fade(db: float, time: float, start := false, stop := false) -> void:
	if _mute:
		return
	if _tween:
		_tween.kill()
	if start and not _music.playing:
		_music.volume_db = -40.0
		_music.play()
	_tween = create_tween()
	_tween.tween_property(_music, "volume_db", db, time)
	if stop:
		_tween.tween_callback(_music.stop)
