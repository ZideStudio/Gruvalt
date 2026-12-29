class_name InfoTips
extends RefCounted
## Cartes d'information hors tutoriel, chacune montrée une seule fois par joueur (InfoPanel.tip), puis relue aux
## Archives du terminal (rangées par ArchivesIndex.TIPS) : le premier groupe,
## le premier boss vaincu, le premier boss perdu, l'arrivée dans la phase 2 (puis ses nouveautés), s'accroupir (2 min de jeu après le tutoriel),
## le premier bloc de cuivre (il ouvre le cours du marché du collecteur, MarketScreens : repère sur son premier écran),
## la première pénurie de la Bourse (Shortage), les missions débloquées (repère sur le terminal), le premier versement du seau après un achat de « vitesse de vidage » (le secouer le vide plus vite : Bucket.rate),
## les premières lunettes RA (ArOverlay), la fin du premier bonus (Bonuses) ; fin de la phase 2 : la caisse du boss, la deuxième mort dehors, la phase 3.

const CROUCH_AFTER := 120.0  # temps de jeu après le tutoriel avant l'astuce de l'accroupi (s)
const CROUCH := 15.0
const GROUP := 10.0  # durées (s)
const WON := 10.0
const LOST := 15.0
const PHASE := 15.0
const COPPER := 15.0
const SHORTAGE := 18.0
const MISSIONS := 20.0
const SHAKE := 12.0
const GLASSES := 15.0
const BONUS := 15.0
const STORY := 18.0  # fin de la phase 2 : réparer, comprendre, la vérité
const NEEDS := 21.0  # durée des cartes des besoins vitaux (s)


## Carte de l'astuce id (aussi relue au terminal, TerminalArchives).
static func card(w: MineFloor, id: String) -> Dictionary:
	match id:
		"group":
			return InfoPanel.card(w.tr("TIP_GROUP"), w.tr("TIP_GROUP_TEXT") % Settings.key_label("chat"), InfoArt.new("group"), GROUP, true)
		"boss_won":
			return InfoPanel.card(w.tr("TIP_BOSS_WON"), w.tr("TIP_BOSS_WON_TEXT"), board(w), WON, true)
		"boss_lost":
			return InfoPanel.card(w.tr("TIP_BOSS_LOST"), w.tr("TIP_BOSS_LOST_TEXT"), board(w), LOST, true)
		"copper":
			return InfoPanel.card(w.tr("TIP_COPPER"), w.tr("TIP_COPPER_TEXT"), collector(w), COPPER, true)
		"shortage":
			return InfoPanel.card(w.tr("TIP_SHORTAGE"), w.tr("TIP_SHORTAGE_TEXT"), collector(w), SHORTAGE, true)
		"missions":
			return InfoPanel.card(w.tr("TIP_MISSIONS"), w.tr("TIP_MISSIONS_TEXT"), InfoArt.icon("missions"), MISSIONS, true)
		"phase_2":
			return InfoPanel.card(w.tr("TIP_PHASE_2"), w.tr("TIP_PHASE_2_TEXT"), InfoShot.green(w), PHASE, true)
		"phase_2_news":
			return InfoPanel.card(w.tr("TIP_PHASE_2_NEWS"), w.tr("TIP_PHASE_2_NEWS_TEXT"), BoardPhase.art(2), PHASE, true)
		"bonus":
			return InfoPanel.card(w.tr("TIP_BONUS"), w.tr("TIP_BONUS_TEXT"), InfoArt.icon("bonus_star"), BONUS, true)
		"bucket_shake":
			var art := InfoArt.icon("bucket")
			art.kind = "shake"  # flèches gauche et droite autour du seau
			return InfoPanel.card(w.tr("TIP_BUCKET_SHAKE"), w.tr("TIP_BUCKET_SHAKE_TEXT"), art, SHAKE, true)
		"ar_glasses":
			return InfoPanel.card(w.tr("TIP_AR_GLASSES"), w.tr("TIP_AR_GLASSES_TEXT") % Settings.key_label("toggle_hud"),
				InfoArt.icon("glasses"), GLASSES, true)
		"repair":
			return InfoPanel.card(w.tr("TIP_REPAIR"), w.tr("TIP_REPAIR_TEXT"), InfoArt.icon("screwdriver"), STORY, true)
		"understood":
			return InfoPanel.card(w.tr("TIP_UNDERSTOOD"), w.tr("TIP_UNDERSTOOD_TEXT"), InfoShot.green(w), STORY, true)
		"phase_3":
			return InfoPanel.card(w.tr("TIP_PHASE_3"), w.tr("TIP_PHASE_3_TEXT"), InfoShot.green(w), STORY, true)
	if id.begins_with("needs"):
		return _needs_card(w, id)
	return InfoPanel.card(w.tr("TIP_CROUCH"), w.tr("TIP_CROUCH_TEXT") % Settings.key_label("crouch"), InfoArt.icon("crouch"), CROUCH, true)


static func _needs_card(w: MineFloor, id: String) -> Dictionary:
	var key := id.to_upper()
	var text := w.tr("TIP_" + key + "_TEXT")
	if id in ["needs_food", "needs_toilet"]:  # les seuls textes qui nomment une touche
		text = text % Settings.key_label("hit" if id == "needs_food" else "grab")
	var icon: String = {"needs": "food", "needs_food": "drink", "needs_sleep": "sleep", "needs_toilet": "bladder"}[id]
	return InfoPanel.card(w.tr("TIP_" + key), text, InfoArt.icon(icon, IconNeeds.COLORS[icon]), NEEDS, true)


static func group(w: MineFloor) -> Dictionary:
	return card(w, "group")


static func shortage(w: MineFloor) -> void:
	w.hud.info.tip("shortage", func(): return card(w, "shortage"))


## Missions débloquées : elles paient la moitié des étages ; qui les ignorerait croirait les prix trop hauts.
static func missions(w: MineFloor) -> void:
	if not GameState.available("missions") or not fresh("missions"):
		return
	w.hud.info.tip("missions", func(): return card(w, "missions"))
	_point(w, func(): return w.terminal.screen.global_position if is_instance_valid(w.terminal) else null, MISSIONS)


## Repère du HUD sur at, le temps d'une carte.
static func _point(w: MineFloor, at: Callable, time: float) -> void:
	w.hud.marker.point(at)
	w.get_tree().create_timer(time).timeout.connect(func():
		if is_instance_valid(w) and w.hud.marker.target == at:
			w.hud.marker.point(Callable()))


static func bucket_shake(w: MineFloor) -> void:
	w.hud.info.tip("bucket_shake", func(): return card(w, "bucket_shake"))


## Pas encore montrée à ce joueur.
static func fresh(id: String) -> bool:
	return not id in Settings.get_value("tips")


## Fin du premier bonus : devant les cartes qu'il a fait attendre.
static func bonus(w: MineFloor) -> void:
	w.hud.info.tip("bonus", func(): return card(w, "bonus"), true)


static func ar_glasses(w: MineFloor) -> void:
	w.hud.info.tip("ar_glasses", func(): return card(w, "ar_glasses"))


static func boss_won(w: MineFloor) -> void:
	w.hud.info.tip("boss_won", func(): return card(w, "boss_won"))


static func boss_lost(w: MineFloor) -> void:
	w.hud.info.tip("boss_lost", func(): return card(w, "boss_lost"))


## Premier bloc de cuivre posé dans notre salle : le cours du marché s'ouvre pour cette partie, la carte une fois par
## joueur, et le repère du HUD pointe le premier écran (page 1, flanc gauche) le temps de la carte.
static func copper(w: MineFloor) -> void:
	if GameState.journal.has("market"):
		return
	GameState.journal.find("market")
	w.hud.info.tip("copper", func(): return card(w, "copper"))
	var at := func():
		var c := w.collector
		if not is_instance_valid(c) or not is_instance_valid(c.screens) or c.screens.screens.is_empty():
			return null
		return c.screens.screens[0].global_position
	_point(w, at, COPPER)


static func phase(w: MineFloor) -> void:
	if GameState.phase == 2:
		w.hud.info.tip("phase_2", func(): return card(w, "phase_2"))
		w.hud.info.tip("phase_2_news", func(): return card(w, "phase_2_news"))  # nouvelles améliorations et mécaniques
		# Le principe des besoins attend leur arrivée (-22) : il ouvre la première leçon (NeedsTutorial).
	elif GameState.phase == 3 and GameState.prestige == 0:
		w.hud.info.tip("phase_3", func(): return card(w, "phase_3"))


## Fin de la phase 2 : la caisse du boss (repair, repère sur le tableau électrique de la cabine), la deuxième mort
## dehors (understood, repère sur ses portes), le temps de la carte.
static func story(w: MineFloor, id: String) -> void:
	w.hud.info.tip(id, func(): return card(w, id))
	var at := func():
		if id == "understood":
			return w.elevator.cabin.global_position + Vector3(0, 1.3, Elevator.HALF.z)
		var f := w.elevator.fuses
		return f.global_position if is_instance_valid(f) else null
	_point(w, at, STORY)


## Mot de la fin du tutoriel : les hologrammes attendent qu'il s'en aille (Holograms.hush), puis reviennent avec l'info
## Multijoueur si un ami est déjà là. Statique : le lambda ne retient pas le Tutorial, libéré aussitôt.
static func tutorial_end(w: MineFloor) -> void:
	var c := TutorialSteps.card(w, "END")
	w.holos.hush = true
	c.on_end = func():
		if is_instance_valid(w):
			w.holos.hush = false
			w.hud.info.group()
	w.hud.info.push(c)
	crouch_later(w)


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


## Le collecteur de biais, son flanc droit (écran du cours du marché) bien en vue.
static func collector(w: MineFloor) -> InfoShot:
	var c := w.collector
	return InfoShot.at(w, c.to_global(Vector3(2.6, 1.9, 2.8)), c.to_global(Vector3(0.4, 1.3, 0)))


## Le grand écran, vu de face, d'assez loin pour qu'il tienne dans l'image avec un peu de salle autour.
static func board(w: MineFloor) -> InfoShot:
	var b := w.board
	var back := b.dims.x * 0.95  # l'écran regarde vers +z local
	return InfoShot.at(w, b.to_global(Vector3(0.6, -0.4, back)), b.to_global(Vector3(0, -0.15, 0)))
