class_name TutorialSteps
extends RefCounted
## Contenu des étapes du tutoriel (Tutorial) : leur carte d'information (titre, texte, image, durée), ce que pointe
## le repère, et leur condition de réussite. Les touches citées sont celles des paramètres.

const UNLOCK := "grab"  # objet à débloquer au terminal : les gants
## Repère dans l'écran du terminal (TerminalCue), par étape : ce qu'il faut cliquer, le plus proche du but d'abord.
const SCREEN_CUES := {"UNLOCK": ["buy:" + UNLOCK, "tab:glove", "upgrades", "back"]}
const PRICE := 10.0  # durée de la carte du prix des gants (s)
const LINGER := 10.0  # objectif regardé : sa carte reste encore ce temps (s)
const END := 15.0  # durée du mot de la fin (s)
const GAZE := 0.93  # cosinus de l'écart entre la vue et l'écran de l'objectif
const NEAR := 3.5  # distance à l'écran de l'objectif


## Ce que coûtent les gants (UNLOCK au niveau 0) : « gagnez » et « stockez » en reprennent les chiffres exacts.
static func cost() -> float:
	return Economy.upgrade_cost(UNLOCK, 0)


static func frags() -> Dictionary:
	return Economy.upgrade_fragments(UNLOCK, 0)


## « 2 {ore:stone} » : nombre et icône de chaque pépite demandée.
static func frags_text() -> String:
	var parts := PackedStringArray()
	for m in frags():
		parts.append("%d {ore:%s}" % [frags()[m], m])
	return " + ".join(parts)


## Touche d'une action, entre crochets comme dans l'aide ; insécable : elle ne se coupe pas en fin de ligne.
static func key(action: String) -> String:
	return ("[%s]" % Settings.key_label(action)).replace(" ", char(0xA0))


static func card(w: MineFloor, step: String) -> Dictionary:
	var top := int(Economy.data.floor_min)
	match step:
		"MOVE":
			var moves := " ".join(["forward", "left", "back", "right"].map(func(a): return key(a)))
			return InfoPanel.card(w.tr("TUTO_MOVE"), w.tr("TUTO_MOVE_TEXT") % moves, InfoArt.new("keys"))
		"ENTER":
			return InfoPanel.card(w.tr("TUTO_ENTER"), w.tr("TUTO_ENTER_TEXT") % top)
		"BREAK":
			var b := w.level.to_global(w.blocks.cell_center(_cell(w)))
			return InfoPanel.card(w.tr("TUTO_BREAK"), w.tr("TUTO_BREAK_TEXT") % [key("tool_1"), key("hit")],
				InfoShot.at(w, b + Vector3(-1.7, 1.6, 2.9), b + Vector3(0, 0.5, 0)))
		"SELL":
			var col := w.collector
			return InfoPanel.card(w.tr("TUTO_SELL"), w.tr("TUTO_SELL_TEXT") % [key("hit"), key("hit")],
				InfoShot.at(w, col.to_global(Vector3(1.6, 1.7, 3.4)), col.to_global(Vector3(0, 0.9, 0.8))))
		"EARN":
			return InfoPanel.card(w.tr("TUTO_EARN") % UiKit.money(cost()), w.tr("TUTO_EARN_TEXT"), InfoTips.board(w))
		"POWER":
			return InfoPanel.card(w.tr("TUTO_POWER"), w.tr("TUTO_POWER_TEXT") % key("grab"), _terminal_shot(w))
		"PRICE":
			return InfoPanel.card(w.tr("TUTO_PRICE"), w.tr("TUTO_PRICE_TEXT") % [UiKit.money(cost()), frags_text()],
				InfoArt.icon("glove"), PRICE, true)
		"STORE":
			var bin := w.storage
			return InfoPanel.card(w.tr("TUTO_STORE") % frags_text(), w.tr("TUTO_STORE_TEXT"),
				InfoShot.at(w, bin.to_global(Vector3(-0.9, 1.75, 2.4)), bin.to_global(Vector3(0.2, 1.1, 0))))
		"UNLOCK":
			return InfoPanel.card(w.tr("TUTO_UNLOCK"), w.tr("TUTO_UNLOCK_TEXT"), InfoArt.icon("glove"))
		"ELEVATOR":
			var door := w.level.to_global(Vector3(0, 1.25, -MineFloor.room_half(w.blocks.field.size)))
			var look := door.lerp(w.call_button.global_position, 0.35)
			return InfoPanel.card(w.tr("TUTO_ELEVATOR"), w.tr("TUTO_ELEVATOR_TEXT") % key("grab"),
				InfoShot.at(w, door + Vector3(0.7, 0.45, 4.2), look))
		"OBJECTIVE":
			var sp := w.elevator.screen_price
			return InfoPanel.card(w.tr("TUTO_OBJECTIVE"), w.tr("TUTO_OBJECTIVE_TEXT") % [top + 1],
				InfoShot.at(w, sp.to_global(Vector3(0.1, -0.15, 1.1)), sp.global_position, 38.0), 0.0, false, LINGER)
	var r := MineFloor.room_half(w.blocks.field.size)  # END : la salle vue d'en haut, depuis l'ascenseur
	return InfoPanel.card(w.tr("TUTO_END"), w.tr("TUTO_END_TEXT"),
		InfoShot.at(w, w.level.to_global(Vector3(r * 0.6, MineFloor.HEIGHT * 0.55, -r + 1.0)), w.level.to_global(Vector3(-r * 0.15, 0.5, r * 0.25)), 50.0),
		END, true)


## Le terminal et son bouton de marche, de trois quarts.
static func _terminal_shot(w: MineFloor) -> InfoShot:
	var term := w.terminal
	return InfoShot.at(w, term.to_global(Vector3(0.75, 1.5, 1.9)), term.to_global(Vector3(0.12, 1.2, 0)))


## Ce que pointe le repère (position globale), ou null.
static func target(t: Tutorial, step: String) -> Variant:
	var w := t.w
	match step:
		"ENTER":
			return w.level.to_global(Vector3(0, 1.2, 0))
		"BREAK":
			return _block(w)
		"SELL", "EARN":
			return _loop(w, w.collector.mouth())
		"STORE":
			return _loop(w, w.storage.mouth_point())
		"POWER":
			return t.terminal.power.button.global_position if t.terminal else null
		"PRICE", "UNLOCK":
			return t.terminal.screen.global_position if t.terminal else null
		"ELEVATOR":
			return w.call_button.global_position if is_instance_valid(w.call_button) else null
		"OBJECTIVE":
			return w.elevator.screen_price.global_position
	return null


static func done(t: Tutorial, step: String) -> bool:
	var w := t.w
	match step:
		"MOVE":
			return t.keys.size() >= 2 and t.looked >= Tutorial.LOOK
		"ENTER":  # sorti de la cabine, bien avancé dans la salle
			var e := w.elevator
			return not e.riding and not e._player_near() and w.player.global_position.z > 1.5 \
				and absf(w.player.global_position.y - w.level.global_position.y) < 3.0
		"BREAK":
			return t.fired.has("break")
		"SELL":
			return t.fired.has("sell")
		"EARN":
			return GameState.money >= cost()
		"POWER":
			return t.terminal == null or t.terminal.power.on
		"STORE":
			for m in frags():
				if GameState.stored(m) < int(frags()[m]):
					return false
			return true
		"UNLOCK":
			return GameState.level(UNLOCK) > 0
		"ELEVATOR":
			return w.elevator.is_open
		"OBJECTIVE":  # l'écran de l'objectif, regardé de près
			var cam := w.player.cam
			var to := w.elevator.screen_price.global_position - cam.global_position
			return GameState.objective_seen and to.length() < NEAR and -cam.global_basis.z.dot(to.normalized()) > GAZE
	return false  # PRICE, END : minutée ou passée


## Pépites en main : leur destination ; sinon la pépite la plus proche, ou à défaut un bloc à casser.
static func _loop(w: MineFloor, dest: Vector3) -> Variant:
	if not w.player.held.is_empty():
		return dest
	for f in w.fragments_near(w.player.global_position, MineFloor.room_half(w.blocks.field.size) * 2.0):
		if not f in w.player.held:
			return f.global_position + Vector3(0, 0.25, 0)
	var b: Variant = _block(w)
	return b if b != null else dest


## Le bloc du dessus de la pile la plus proche du joueur, un peu au-dessus de lui ; null s'il n'y en a pas.
static func _block(w: MineFloor) -> Variant:
	var best: Variant = null
	var best_d := INF
	for v in w.blocks.views:
		var top: Node3D = null
		for b in (v if v is Array else []):
			if is_instance_valid(b):
				top = b
		if top:
			var p: Vector3 = top.global_position + Vector3(0, MineFloor.CELL * 0.75, 0)
			var d := p.distance_squared_to(w.player.global_position)
			if d < best_d:
				best = p
				best_d = d
	return best


## Cellule montrée : la plus proche de l'ascenseur (la seule, au premier étage).
static func _cell(w: MineFloor) -> int:
	var lift := Vector3(0, 0, -MineFloor.room_half(w.blocks.field.size))
	var best := 0
	for i in w.blocks.field.cells.size():
		if w.blocks.cell_center(i).distance_squared_to(lift) < w.blocks.cell_center(best).distance_squared_to(lift):
			best = i
	return best
