class_name InfoTips
extends RefCounted
## Cartes d'information hors tutoriel, chacune montrée une seule fois par joueur (InfoPanel.tip) : le premier groupe,
## le premier boss vaincu, le premier boss perdu, l'arrivée dans la phase 2, s'accroupir (2 min de jeu après le tutoriel).

const CROUCH_AFTER := 120.0  # temps de jeu après le tutoriel avant l'astuce de l'accroupi (s)
const CROUCH := 15.0
const GROUP := 10.0  # durées (s)
const WON := 10.0
const LOST := 15.0
const PHASE := 15.0


const NEEDS := 14.0  # durée des cartes des besoins vitaux (s)

const IDS := ["group", "boss_won", "boss_lost", "phase_2", "needs", "needs_food", "needs_sleep", "needs_toilet", "crouch"]  # dans l'ordre de l'onglet Tutoriels du terminal


## Carte de l'astuce id (aussi relue au terminal, TerminalGuide).
static func card(w: MineFloor, id: String) -> Dictionary:
	match id:
		"group":
			return InfoPanel.card(w.tr("TIP_GROUP"), w.tr("TIP_GROUP_TEXT") % Settings.key_label("chat"), InfoArt.new("group"), GROUP, true)
		"boss_won":
			return InfoPanel.card(w.tr("TIP_BOSS_WON"), w.tr("TIP_BOSS_WON_TEXT"), board(w), WON, true)
		"boss_lost":
			return InfoPanel.card(w.tr("TIP_BOSS_LOST"), w.tr("TIP_BOSS_LOST_TEXT"), board(w), LOST, true)
		"phase_2":
			return InfoPanel.card(w.tr("TIP_PHASE_2"), w.tr("TIP_PHASE_2_TEXT"), InfoShot.green(w), PHASE, true)
	if id.begins_with("needs"):
		return _needs_card(w, id)
	return InfoPanel.card(w.tr("TIP_CROUCH"), w.tr("TIP_CROUCH_TEXT") % Settings.key_label("crouch"), InfoArt.icon("crouch"), CROUCH, true)


static func _needs_card(w: MineFloor, id: String) -> Dictionary:
	var key := id.to_upper()
	var text := w.tr("TIP_" + key + "_TEXT")
	if id != "needs":
		text = text % Settings.key_label("hit" if id == "needs_food" else "grab")
	var icon: String = {"needs": "food", "needs_food": "drink", "needs_sleep": "sleep", "needs_toilet": "bladder"}[id]
	return InfoPanel.card(w.tr("TIP_" + key), text, InfoArt.icon(icon, IconNeeds.COLORS[icon]), NEEDS, true)


static func group(w: MineFloor) -> Dictionary:
	return card(w, "group")


static func boss_won(w: MineFloor) -> void:
	w.hud.info.tip("boss_won", func(): return card(w, "boss_won"))


static func boss_lost(w: MineFloor) -> void:
	w.hud.info.tip("boss_lost", func(): return card(w, "boss_lost"))


static func phase(w: MineFloor) -> void:
	if GameState.phase == 2:
		w.hud.info.tip("phase_2", func(): return card(w, "phase_2"))
		w.hud.info.tip("needs", func(): return card(w, "needs"))  # le principe ; les gestes sont des leçons forcées (NeedsTutorial)


## Tutoriel fini : l'astuce de l'accroupi attend CROUCH_AFTER s de jeu (minuteur de la racine : il survit aux
## changements d'étage, s'arrête avec la partie en pause).
static func crouch_later(w: MineFloor) -> void:
	if "crouch" in Settings.get_value("tips") or w.has_node("CrouchTip"):
		return
	var t := Timer.new()
	t.name = "CrouchTip"
	t.one_shot = true
	t.autostart = true
	t.wait_time = CROUCH_AFTER
	t.timeout.connect(func():
		t.queue_free()
		w.hud.info.tip("crouch", func(): return card(w, "crouch")))
	w.add_child(t)


## Le grand écran, vu de face, d'assez loin pour qu'il tienne dans l'image avec un peu de salle autour.
static func board(w: MineFloor) -> InfoShot:
	var b := w.board
	var back := b.dims.x * 0.95  # l'écran regarde vers +z local
	return InfoShot.at(w, b.to_global(Vector3(0.6, -0.4, back)), b.to_global(Vector3(0, -0.15, 0)))
