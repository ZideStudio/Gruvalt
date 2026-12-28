class_name HologramSounds
extends RefCounted
## Sons d'un hologramme (Hologram), placés sur lui : ses pas, discrets, métalliques et brouillés, seulement tout près ;
## ses coups de pioche sur ses blocs (Pose.strikes), différents des nôtres, même caché dans nos blocs : on entend
## miner tout le groupe, sans que ça couvre la partie. Sons synthétisés (tools/synth : holo_step, holo_hit).

const STEP_DB := -31.0
const HIT_DB := -14.0
const HEAR := 14.0  ## m : ses pas au-delà ne sonnent pas (les lecteurs partagés restent aux sons proches)

var _strikes := -1  ## dernier compteur lu ; -1 : pas encore (le premier ne sonne pas)


## here : il est dans notre salle (porte ouverte, poses fraîches) ; ear : notre caméra.
func step(h: Hologram, p: Pose, here: bool, dissolve: float, ear: Vector3) -> void:
	if here and _strikes >= 0 and p.strikes != _strikes:
		h.w.sfx.at("synth_holo_hit", h.center(), HIT_DB, 0.06)
		GameState.journal.group.add("hits")  # statistiques du groupe : coups de pioche entendus
	_strikes = p.strikes if here else -1
	if h.rig.footfall:
		h.rig.footfall = false
		if dissolve > 0.2 and h.center().distance_to(ear) < HEAR:
			h.w.sfx.at("synth_holo_step", h.global_position, STEP_DB + linear_to_db(dissolve), 0.1)
