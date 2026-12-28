class_name Sfx
extends Node3D
## Bruitages (sounds/) : chargés à leur première lecture, joués par des lecteurs réutilisés, en 3D pour ce qui a une
## place dans la salle, sans position sinon (interface). Les sons fréquents ont un débit plafonné (LIMIT). Les chocs
## des pépites se devinent à leur vitesse qui change d'un coup : pas de suivi de contacts sur des centaines de corps.
## Rien en headless : son pilote audio factice ne libère jamais les lectures (fuites signalées à la fermeture).
## Chaque son part sur le bus de sa catégorie (AudioBuses.of ; volumes réglés à part dans les paramètres).
## Sons générés par tools/synth/render.py : notes du piano (note_<midi>, sounds/piano) et bruitages (synth_<nom>,
## sounds/synth). Boucles (loop) : un lecteur à elles, le temps qu'elles servent (sifflement, eau qui coule).

const FILES := {
	"bell": "elevator_bell.wav", "beep": "extractor_beep.wav", "upgrade": "upgrade.mp3", "clink": "nugget_clink.wav",
	"whoosh": "whoosh.wav", "step": "tutorial_step.wav", "break": "block_break.wav", "pick": "nugget_clink.wav",
	"hit_1": "pickaxe/hit_1.wav", "hit_2": "pickaxe/hit_2.wav", "hit_3": "pickaxe/hit_3.wav",
	"hit_4": "pickaxe/hit_4.wav", "hit_5": "pickaxe/hit_5.wav", "doors": "elevator_doors.wav",
	"hover": "ui_hover.mp3", "click": "ui_click.mp3", "full": "vacuum_full.wav",
	"flap_open": "extractor_open.wav", "flap_close": "extractor_close.wav", "lift": "boss_lift.wav",
	"land": "blocks_land.wav", "error": "error.wav", "alarm": "trial_alarm.wav", "trial_won": "trial_won.wav",
	"trial_lost": "trial_lost.wav", "boss_won": "boss_won.wav", "boss_lost": "boss_lost.wav",
	"jump": "player_jump.wav", "crouch": "player_crouch.wav", "slide": "player_slide.wav",
}
const HITS := 5  # coups de pioche enregistrés (sounds/pickaxe)
const POOL := 16  # lecteurs 3D
const FLAT := 3  # lecteurs d'interface
const WIDE := 16.0  # m jusqu'où un son de salle (wide) garde tout son volume
const HOVER_DB := -4.0  # survol d'un texte ou d'un bouton (menu, écrans du jeu)
const LIMIT := {"clink": 0.035, "pick": 0.05, "whoosh": 0.07, "synth_sell_1": 0.03, "synth_sell_2": 0.03,
	"synth_sell_3": 0.03, "synth_sell_4": 0.03, "synth_sell_5": 0.03, "synth_holo_step": 0.06, "synth_holo_hit": 0.04,
	"synth_slot_tick": 0.035}  # écart minimal entre deux lectures (s)
const IMPACT := 1.2  # saut de vitesse d'une pépite entre deux passages qui fait un choc (m/s)
const EAR := 10.0  # m autour du joueur : chocs de pépites suivis (au-delà, à peine audibles ; des milliers en phase 3)
const HEARD := 384  # pépites suivies au plus à chaque passage

var w: MineFloor
var _streams := {}
var _players: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _wide := AudioStreamPlayer3D.new()  # son de salle (wide), un à la fois
var _last := {}  # son -> instant de sa dernière lecture (s)
var _tick := 0
var _mute := DisplayServer.get_name() == "headless"


func _init(world: MineFloor) -> void:
	w = world


func _ready() -> void:
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 3.0
		p.max_distance = 45.0
		add_child(p)
		_players.append(p)
	_wide.unit_size = WIDE
	add_child(_wide)
	for i in FLAT:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS  # sons du menu, partie en pause comprise
		add_child(p)
		_flat.append(p)


func _exit_tree() -> void:
	for p in get_children():
		if p is AudioStreamPlayer3D or p is AudioStreamPlayer:
			p.stop()


func _stream(id: String) -> AudioStream:
	if not _streams.has(id):
		_streams[id] = load("res://sounds/" + _path(id))
	return _streams[id]


func _path(id: String) -> String:
	if FILES.has(id):
		return FILES[id]
	if id.begins_with("note_"):
		return "piano/%s.wav" % id.trim_prefix("note_")
	return "synth/%s.wav" % id.trim_prefix("synth_")


func _allowed(id: String) -> bool:
	var gap: float = LIMIT.get(id, 0.0)
	if gap <= 0.0:
		return true
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(id, -1.0)) < gap:
		return false
	_last[id] = now
	return true


## Son placé dans le monde ; db : volume, pitch : écart de hauteur tiré au hasard (± fraction), start : départ dans
## le fichier (s) ; bus : celui de sa catégorie si vide (AudioBuses).
func at(id: String, pos: Vector3, db := 0.0, pitch := 0.0, start := 0.0, bus := "") -> void:
	if _mute or not _allowed(id):
		return
	var p := _free()
	p.stream = _stream(id)
	p.global_position = pos
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-pitch, pitch)
	p.bus = bus if not bus.is_empty() else AudioBuses.of(id)
	p.play(start)


## Lecteur libre ; tous occupés, celui dont le son est le plus près de finir : jamais une sonnerie coupée en plein élan.
func _free() -> AudioStreamPlayer3D:
	var best := _players[0]
	var least := INF
	for p in _players:
		if not p.playing:
			return p
		var left := p.stream.get_length() - p.get_playback_position()
		if left < least:
			least = left
			best = p
	return best


## Son placé dans le monde que toute la salle doit entendre (at se tait à 45 m, moins que d'un coin à l'autre) : db jusqu'à
## WIDE m, 9 dB de moins au fond, et jamais plus fort de près.
func wide(id: String, pos: Vector3, db := 0.0) -> void:
	if _mute:
		return
	_wide.stream = _stream(id)
	_wide.global_position = pos
	_wide.volume_db = db
	_wide.max_db = db
	_wide.bus = AudioBuses.of(id)
	_wide.play()


## Son en boucle placé dans le monde, jusqu'à stop_loop ; db : volume. null en headless.
func loop(id: String, pos: Vector3, db := 0.0) -> AudioStreamPlayer3D:
	if _mute:
		return null
	var s := _stream(id)
	if s is AudioStreamWAV and (s as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED:
		var wav := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
		_streams[id] = wav
		s = wav
	var p := AudioStreamPlayer3D.new()
	p.unit_size = 3.0
	p.max_distance = 45.0
	p.stream = s
	p.volume_db = db
	p.bus = AudioBuses.of(id)
	add_child(p)
	p.global_position = pos
	p.play(randf() * s.get_length())  # deux boucles voisines ne battent pas ensemble
	return p


## Arrête la boucle p (sans effet si elle l'est déjà : la poignée peut être libérée) ; fade : en autant de secondes, comme un
## moteur qui ralentit, de plus en plus grave et faible.
func stop_loop(p, fade := 0.0) -> void:
	if not is_instance_valid(p):
		return
	if fade <= 0.0 or not p.is_inside_tree():
		p.stop()
		p.queue_free()
		return
	var tw: Tween = p.create_tween().set_parallel()
	tw.tween_property(p, "volume_db", p.volume_db - 45.0, fade).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(p, "pitch_scale", 0.6, fade)
	tw.chain().tween_callback(p.queue_free)


## Coupe en fondu un son long (id) lancé par at et qui joue encore : une sonnerie interrompue.
func cut(id: String, fade := 0.7) -> void:
	var s: AudioStream = _streams.get(id)
	for p in _players:
		if p.playing and p.stream == s:
			var tw := p.create_tween()
			tw.tween_property(p, "volume_db", -60.0, fade).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func() -> void:
				if p.stream == s:  # sinon, déjà repris par un autre son
					p.stop())


## Son d'interface, sans position.
func ui(id: String, db := 0.0) -> void:
	if _mute:
		return
	var p := _flat[0]
	for f in _flat:
		if not f.playing:
			p = f
			break
	p.stream = _stream(id)
	p.volume_db = db
	p.bus = AudioBuses.of(id, true)
	p.play()


## Coup de pioche n sur un bloc (1 au premier) : au-delà des coups enregistrés, le dernier.
func hit(n: int, pos: Vector3, db := 0.0) -> void:
	at("hit_%d" % clampi(n, 1, HITS), pos, -3.0 + db, 0.03)


## Chocs des pépites, une frame physique sur deux : un saut de vitesse que ne leur imposent ni les mains, ni
## l'aspirateur, ni un collecteur (entre elles, contre un mur, au sol). Discrets, plus forts pour un gros choc.
func _physics_process(_delta: float) -> void:
	_tick += 1
	if _tick % 2 == 1:
		return
	var frame := Engine.get_physics_frames()
	var held := w.player.held
	for f in w.frags.in_sphere(w.player.global_position, EAR, HEARD):
		var v := f.linear_velocity
		var dv := (v - f.last_v).length()
		var fresh := frame - f.heard <= 2  # suivie au passage d'avant : sinon sa vitesse gardée est trop vieille
		f.last_v = v
		f.heard = frame
		if fresh and dv > IMPACT and frame - f.towed > 3 and frame - f.claimed > 3 and frame - f.pulled > 3 and not f in held:
			at("clink", f.global_position, clampf(-22.0 + dv * 1.5, -22.0, -6.0), 0.15)
