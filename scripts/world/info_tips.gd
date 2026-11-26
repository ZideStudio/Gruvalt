class_name InfoTips
extends RefCounted
## Cartes d'information hors tutoriel, chacune montrée une seule fois par joueur (InfoPanel.tip) : le premier groupe,
## le premier boss vaincu, le premier boss perdu, l'arrivée dans la phase 2.

const GROUP := 10.0  # durées (s)
const WON := 10.0
const LOST := 15.0
const PHASE := 15.0


static func group(w: MineFloor) -> Dictionary:
	return InfoPanel.card(w.tr("TIP_GROUP"), w.tr("TIP_GROUP_TEXT") % Settings.key_label("chat"), InfoArt.new("group"), GROUP, true)


static func boss_won(w: MineFloor) -> void:
	w.hud.info.tip("boss_won", func(): return InfoPanel.card(w.tr("TIP_BOSS_WON"), w.tr("TIP_BOSS_WON_TEXT"), board(w), WON, true))


static func boss_lost(w: MineFloor) -> void:
	w.hud.info.tip("boss_lost", func(): return InfoPanel.card(w.tr("TIP_BOSS_LOST"), w.tr("TIP_BOSS_LOST_TEXT"), board(w), LOST, true))


static func phase(w: MineFloor) -> void:
	if GameState.phase == 2:
		w.hud.info.tip("phase_2", func(): return InfoPanel.card(w.tr("TIP_PHASE_2"), w.tr("TIP_PHASE_2_TEXT"), InfoShot.green(w), PHASE, true))


## Le grand écran, vu de face, d'assez loin pour qu'il tienne dans l'image avec un peu de salle autour.
static func board(w: MineFloor) -> InfoShot:
	var b := w.board
	var back := b.dims.x * 0.95  # l'écran regarde vers +z local
	return InfoShot.at(w, b.to_global(Vector3(0.6, -0.4, back)), b.to_global(Vector3(0, -0.15, 0)))
