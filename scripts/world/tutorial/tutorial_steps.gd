class_name TutorialSteps
extends RefCounted
## Contenu des étapes du tutoriel (Tutorial) : leur carte d'information (titre, texte, image, durée), ce que pointe
## le repère, et leur condition de réussite. Les touches citées sont celles des paramètres. Argent et pépites se
## comptent depuis l'affichage de la carte (Tutorial.start) : rien d'amassé avant ne la valide d'office.

const UNLOCK := "grab"  # amélioration à acheter au terminal : la prise des gants (niveau 1 : deux pépites à la fois)
const TAB := "glove"  # son onglet, ouvert à POWER pour en voir le prix
## Repère dans l'écran du terminal (TerminalCue), par étape : ce qu'il faut cliquer, le plus proche du but d'abord.
const SCREEN_CUES := {"POWER": ["tab:" + TAB, "upgrades", "back"], "UNLOCK": ["buy:" + UNLOCK, "tab:" + TAB, "upgrades", "back"]}
const END := 15.0  # durée du mot de la fin (s)
const LOOK_MARGIN := 0.1  # autour de l'écran de l'objectif, le regard compte encore (m)
const LOOK_SHORT := 0.15  # le rayon de vue s'arrête avant l'écran : son propre cadre ne le cache pas (m)


## Ce que coûte la première amélioration des gants (UNLOCK au niveau 0) : « gagnez » et « stockez » en reprennent les chiffres exacts.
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
		"STORE":
			var bin := w.storage
			return InfoPanel.card(w.tr("TUTO_STORE") % frags_text(), w.tr("TUTO_STORE_TEXT"),
				InfoShot.at(w, bin.to_global(Vector3(-0.9, 1.75, 2.4)), bin.to_global(Vector3(0.2, 1.1, 0))))
		"UNLOCK":
			return InfoPanel.card(w.tr("TUTO_UNLOCK"), w.tr("TUTO_UNLOCK_TEXT"), InfoArt.icon("glove"))
		"OBJECTIVE":  # la porte et son bouton d'appel : ouvrir, puis l'écran de la cabine
			var door := w.level.to_global(Vector3(0, 1.25, -MineFloor.ROOM_HALF))
			var look := door.lerp(w.call_button.global_position, 0.35)
			return InfoPanel.card(w.tr("TUTO_OBJECTIVE"), w.tr("TUTO_OBJECTIVE_TEXT") % [key("grab"), top + 1],
				InfoShot.at(w, door + Vector3(0.7, 0.45, 4.2), look))
	var r := MineFloor.ROOM_HALF  # END : la salle vue d'en haut, depuis l'ascenseur
	return InfoPanel.card(w.tr("TUTO_END"), w.tr("TUTO_END_TEXT"),
		InfoShot.at(w, w.level.to_global(Vector3(r * 0.6, MineFloor.HEIGHT * 0.55, -r + 1.0)), w.level.to_global(Vector3(-r * 0.15, 0.5, r * 0.25)), 50.0),
		END, true)


## Le terminal et son bouton de marche, de trois quarts.
static func _terminal_shot(w: MineFloor) -> InfoShot:
	var term := w.terminal
	return InfoShot.at(w, term.to_global(Vector3(0.75, 1.5, 1.9)), term.to_global(Vector3(0.12, 1.2, 0)))


## Le terminal : son bouton de marche s'il est éteint, sinon son écran.
static func _terminal_target(t: Tutorial) -> Variant:
	if not is_instance_valid(t.terminal):
		return null
	return t.terminal.screen.global_position if t.terminal.power.on else t.terminal.power.button.global_position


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
		"POWER", "UNLOCK":
			return _terminal_target(t)
		"OBJECTIVE":  # portes closes, joueur dehors : le bouton d'appel ; sinon l'écran du prix
			var e := w.elevator
			if not e.is_open and not e._player_near() and is_instance_valid(w.call_button):
				return w.call_button.global_position
			return e.screen_price.global_position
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
			return t.start.has("money") and GameState.money >= t.start.money + cost()
		"POWER":  # allumé, sur l'onglet des gants : le prix de leur amélioration est sous ses yeux
			var term := t.terminal
			return term == null or (term.power.on and term.path == ["upgrades"] and term.tab == TAB)
		"STORE":
			if not t.start.has("stored"):
				return false
			for m in frags():
				if GameState.stored(m) < int(t.start.stored.get(m, 0)) + int(frags()[m]):
					return false
			return true
		"UNLOCK":
			return GameState.level(UNLOCK) > 0
		"OBJECTIVE":  # l'écran du prix regardé, d'où qu'on soit : inutile d'entrer dans la cabine
			return GameState.objective_seen and _looks_at(t, w.elevator.screen_price)
	return false  # END : minutée ou passée


## La vue du joueur tombe sur l'écran (son cadre, à LOOK_MARGIN près), sans mur, porte ni bloc entre eux.
static func _looks_at(t: Tutorial, s: ScreenUI) -> bool:
	var cam := t.w.player.cam
	var inv := s.global_transform.affine_inverse()
	var eye := inv * cam.global_position
	var dir := inv.basis * -cam.global_basis.z
	if eye.z <= 0.0 or dir.z >= 0.0:  # derrière l'écran (il regarde vers +z), ou regard qui s'en détourne
		return false
	var hit := eye + dir * (-eye.z / dir.z)
	var half := s.screen_size * 0.5 + Vector2(LOOK_MARGIN, LOOK_MARGIN)
	if absf(hit.x) > half.x or absf(hit.y) > half.y:
		return false
	var to := s.to_global(hit)
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, to - (to - from).normalized() * LOOK_SHORT, 1)
	return t.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Pépites en main : leur destination ; sinon la pépite la plus proche, ou à défaut un bloc à casser.
static func _loop(w: MineFloor, dest: Vector3) -> Variant:
	if not w.player.held.is_empty():
		return dest
	for f in w.fragments_near(w.player.global_position, MineFloor.ROOM_HALF * 2.0):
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
	var lift := Vector3(0, 0, -MineFloor.ROOM_HALF)
	var best := 0
	for i in w.blocks.field.cells.size():
		if w.blocks.cell_center(i).distance_squared_to(lift) < w.blocks.cell_center(best).distance_squared_to(lift):
			best = i
	return best
