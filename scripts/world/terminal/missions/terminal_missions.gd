class_name TerminalMissions
extends RefCounted
## Page Missions du terminal (débloquée au -4 de la phase 1) : deux sous-onglets, Contrats et Missions globales (les
## faits d'armes de Missions ; ouvertes d'abord s'il n'y a aucun contrat), en une liste qui défile (position gardée quand
## la page se refait) : étoile de suivi (pleine une fois épinglée, MAX au plus, sur le grand écran : BoardMissions), icône,
## intitulé, jauge, récompense ; « RÉCLAMER » une fois finie. Contrats : épinglés, puis les plus avancés, puis les plus
## simples. Missions globales : à réclamer, épinglées, puis de la plus facile (difficulté interne, jamais montrée) à la
## plus dure ; puis celles du prochain étage (brouillées). Tout en bas, estompées : les réclamées (contrats : ceux du
## dernier tirage, Journal.claimed). Une réclamation fait glisser les lignes vers leur nouvelle place (flip). En bas : les étoiles déjà prises (★ X/3).

const ICONS := {"break": "pickaxe", "break_ore": "pickaxe", "sell_ore": "collector", "store_ore": "crate", "earn": "bill",
	"clear": "cube", "trial": "target", "spin": "slot", "roombot": "roombot", "scoop": "bucket", "buy": "upgrade",
	"jackpot": "slot", "boss_fast": "speed", "ride": "roombot", "trick": "throw", "full": "vacuum", "props": "gear",
	"trials_all": "target", "all_ores": "records", "sell": "collector", "store": "crate", "boss": "speed", "claim": "missions",
	"group_trial": "room", "gold": "medal_1", "podium": "medal_3", "short": "up"}


static func build(t: Terminal) -> void:
	t.news.see("page:missions")
	var all: Array = GameState.journal.missions
	var feats := t.sub == "feats" or (t.sub != "contracts" and not all.any(func(m): return not m.feat))
	t.tail = t.tr("FEATS" if feats else "CONTRACTS").to_upper()
	var pend := TerminalNews.pending(["mission:"])
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	t.content.add_child(top)
	for f in [false, true]:
		var b := Button.new()
		b.text = " %s " % t.tr("FEATS" if f else "CONTRACTS").to_upper()
		b.modulate = Color.WHITE if f == feats else Color(1, 1, 1, 0.6)
		b.pressed.connect(func() -> void:
			t.sub = "feats" if f else "contracts"
			t.news.leave()
			t._queue(2))
		top.add_child(b)
		if f != feats and all.any(func(m): return m.feat == f and "mission:%d" % int(m.id) in pend):
			NotifDot.on(b)
	var list := all.filter(func(m): return m.feat == feats)
	list.sort_custom(_before)
	var rows := []  # [clé de la ligne (flip), mission ou id de mission globale]
	for m in list:
		rows.append(["m:%d" % int(m.id), m])
	if feats:  # missions globales du prochain étage, ou qui n'attendent que leur outil : brouillées ; puis les réclamées
		for id in Missions.cfg().feats:
			if Missions.teased(GameState.journal, id):
				rows.append(["lock:" + id, id])
		for id in GameState.journal.feats:  # ordre de réclamation : la dernière tout en bas
			if Missions.cfg().feats.has(id):  # pas une mission retirée du jeu
				rows.append(["done:" + id, TerminalMissionRow.feat_view(id)])
	else:
		for m in GameState.journal.claimed:  # ordre de réclamation : le dernier tout en bas
			rows.append(["done:m:%d" % int(m.id), m])
	var box := TerminalKit.scroller(t.content, 2)
	TerminalKit.keep(t, box, "missions:%s" % feats)
	if rows.is_empty():
		UiKit.label(box, t.tr("NO_MISSIONS"), 10, TerminalKit.DIM)
	for r in rows:
		var slot := Control.new()  # la ligne y glisse (flip) sans que la liste la remette en place
		slot.custom_minimum_size.y = 22
		slot.set_meta("flip", r[0])
		box.add_child(slot)
		if r[0].begins_with("done:"):
			TerminalMissionRow.add_claimed(t, slot, r[1])
		elif r[0].begins_with("lock:"):
			_locked(t, slot, r[1])
		else:
			TerminalMissionRow.add(t, slot, r[1])
	_flip(t, box)
	var foot := HBoxContainer.new()
	t.content.add_child(foot)
	var stars := Missions.pinned().size()
	TerminalKit.line(t, "%s %d/%d" % [t.tr("PINNED"), stars, int(Missions.cfg().pins)], foot).modulate = TerminalKit.DIM.lightened(0.3)
	UiKit.icon(foot, "star_full", 12)


## Missions globales : à réclamer, épinglées, la plus facile (tier), l'ordre d'ouverture. Contrats : les épinglés en tête ;
## puis les plus avancés (à réclamer d'abord) ; à avancée égale, le plus simple (récompense la plus basse).
static func _before(a: Dictionary, b: Dictionary) -> bool:
	if a.feat:
		if Missions.done(a) != Missions.done(b):
			return Missions.done(a)
		if bool(a.pin) != bool(b.pin):
			return a.pin
		var ta := int(Missions.cfg().feats[a.fid].tier)
		var tb := int(Missions.cfg().feats[b.fid].tier)
		if ta != tb:
			return ta < tb
		var ids: Array = Missions.cfg().feats.keys()
		return ids.find(a.fid) < ids.find(b.fid)
	if bool(a.pin) != bool(b.pin):
		return a.pin
	var pa := _progress(a)
	var pb := _progress(b)
	if not is_equal_approx(pa, pb):
		return pa > pb
	return _worth(a) < _worth(b)


## Après une réclamation (Terminal.flip : position de chaque ligne avant) : une fois la page mise en page, chaque ligne
## glisse de son ancienne place à la nouvelle ; la mission réclamée (sa clé "done:") s'estompe en même temps.
static func _flip(t: Terminal, box: Control) -> void:
	var before: Dictionary = t.flip
	t.flip = {}
	if before.is_empty():
		return
	var ref: WeakRef = weakref(box)
	box.get_tree().create_timer(0.0).timeout.connect(func() -> void:
		var col: Control = ref.get_ref()
		if not col:
			return
		for slot in col.get_children():
			var key: String = slot.get_meta("flip", "")
			if not before.has(key) or slot.get_child_count() == 0:
				continue
			var line: Control = slot.get_child(0)
			var dy: float = float(before[key]) - slot.position.y
			var fade: bool = key == before.get("fade", "")
			if is_zero_approx(dy) and not fade:
				continue
			var tw := line.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			if not is_zero_approx(dy):
				line.position.y = dy
				tw.tween_property(line, "position:y", 0.0, FLIP_TIME)
			if fade:
				var dim := line.modulate.a
				line.modulate.a = 1.0
				tw.tween_property(line, "modulate:a", dim, FLIP_TIME))


## Avant une réclamation : où est chaque ligne ; key, la ligne de la mission réclamée, renommée done (sa ligne estompée).
static func remember(t: Terminal, line: Control, key: String, done: String) -> void:
	var col := line.get_parent().get_parent()
	t.flip = {}
	for slot in col.get_children():
		if slot.has_meta("flip"):
			t.flip[slot.get_meta("flip")] = slot.position.y
	if not done.is_empty() and t.flip.has(key):
		t.flip[done] = t.flip[key]
		t.flip.fade = done


const FLIP_TIME := 0.45


static func _progress(m: Dictionary) -> float:
	return clampf(float(m.n) / maxf(1.0, float(m.goal)), 0.0, 1.0)


## Valeur de la récompense : l'argent, plus les pépites au prix de l'étage le plus profond atteint.
static func _worth(m: Dictionary) -> float:
	var r := Missions.reward(m)
	return r.money + (r.count * Economy.fragment_value(r.ore, GameState.max_floor) if r.count > 0 else 0.0)


static func _locked(t: Terminal, box: Control, id: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 22
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiKit.icon(row, "lock", 14, TerminalKit.LOCKED)
	Scramble.make(row, title(t, {"feat": true, "fid": id, "kind": Missions.feat_kind(id), "goal": Missions.feat_goal(id), "detail": ""}))
	t.describe(row, t.tr("FEAT_LOCKED"))


## Intitulé d'une mission (icônes {ore:m}, {bill} comprises). Une mission globale à nom propre (son id est son
## genre : « Gros lot ») a le sien ; les autres comptent comme les contrats (« Cassez 1 500 blocs »).
static func title(t: Node, m: Dictionary) -> String:
	if named(m):
		return t.tr("FEAT_" + str(m.kind).to_upper())
	var key := "MISSION_" + str(m.kind).to_upper()
	match m.kind:
		"break_ore", "sell_ore", "store_ore":
			return t.tr(key) % [int(m.goal), "{ore:%s}" % m.detail]
		"earn":
			return t.tr(key) % UiKit.money(m.goal)
		"break", "clear", "trial", "spin", "roombot", "scoop", "buy", "sell", "store", "boss", "claim", "ride", "trick", "jackpot", "short",\
				"group_trial", "gold", "podium":
			return t.tr(key) % int(m.goal)
	return t.tr(key)


static func named(m: Dictionary) -> bool:
	return m.feat and not Missions.cfg().feats.get(m.get("fid", m.kind), {}).has("kind")


## Avancée : « 12/30 », en argent pour « gagner », en secondes pour la balade.
static func count(m: Dictionary) -> String:
	if m.kind == "earn":
		return "%s/%s" % [UiKit.money(m.n), UiKit.money(m.goal)]
	return "%d/%d" % [int(m.n), int(m.goal)]


## Récompense affichée : argent, ou pépites de la pluie (et le reste en argent) ; contrat réclamé : ce qu'il a rapporté.
static func reward_text(m: Dictionary) -> String:
	var r: Dictionary = m.get("paid", Missions.reward(m))
	var parts := PackedStringArray()
	if r.count > 0:
		parts.append("%d {ore:%s}" % [r.count, r.ore])
	if r.money > 0 or r.count == 0:
		parts.append(UiKit.money(r.money) + " {bill}")
	return " + ".join(parts)
