class_name HologramSounds
extends RefCounted
## Sons d'un hologramme (Hologram), placés sur lui : ses pas et un léger bourdonnement, discrets et seulement tout près ;
## ses coups de pioche sur ses blocs (Pose.strikes), bien audibles et différents des nôtres, même caché dans nos blocs :
## on entend miner tout le groupe. Sons synthétisés (tools/synth : holo_step, holo_hum, holo_hit).

const STEP_DB := -21.0
const HUM_DB := -28.0
const HIT_DB := -4.0
const HEAR := 14.0  ## m : ses pas au-delà ne sonnent pas (les lecteurs partagés restent aux sons proches)
const HUM := 6.0  ## m : bourdonnement allumé en deçà, éteint un mètre plus loin

var _hum: AudioStreamPlayer3D
var _strikes := -1  ## dernier compteur lu ; -1 : pas encore (le premier ne sonne pas)


## here : il est dans notre salle (porte ouverte, poses fraîches) ; ear : notre caméra.
func step(h: Hologram, p: Pose, here: bool, dissolve: float, ear: Vector3) -> void:
	var at := h.center()
	if here and _strikes >= 0 and p.strikes != _strikes:
		h.w.sfx.at("synth_holo_hit", at, HIT_DB, 0.06)
		GameState.journal.group.add("hits")  # statistiques du groupe : coups de pioche entendus
	_strikes = p.strikes if here else -1
	var far := at.distance_to(ear)
	if h.rig.footfall:
		h.rig.footfall = false
		if dissolve > 0.2 and far < HEAR:
			h.w.sfx.at("synth_holo_step", h.global_position, STEP_DB + linear_to_db(dissolve), 0.1)
	if dissolve > 0.01 and far < HUM + (1.0 if _hum else 0.0):
		if not is_instance_valid(_hum):
			_hum = h.w.sfx.loop("synth_holo_hum", at, HUM_DB)
		if _hum:
			_hum.global_position = at
			_hum.volume_db = HUM_DB + linear_to_db(dissolve)
	else:
		stop(h.w)


func stop(w: MineFloor) -> void:
	if _hum:
		w.sfx.stop_loop(_hum)
		_hum = null
