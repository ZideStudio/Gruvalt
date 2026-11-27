class_name TerminalMissions
extends RefCounted
## Page Missions du terminal (débloquée au -4 de la phase 1) : deux sous-onglets, Contrats et Missions globales (les
## faits d'armes de Missions ; ouvertes d'abord s'il n'y a aucun contrat),
## en lignes paginées : étoile de suivi (pleine une fois épinglée, MAX au plus, sur le grand écran : BoardMissions),
## icône, intitulé, jauge, récompense ; « RÉCLAMER » une fois finie. Un fait d'armes pas encore ouvert : intitulé
## brouillé. En bas : les étoiles déjà prises (★ X/3) et la pagination.

const ROWS := 6
const ICONS := {"break": "pickaxe", "break_ore": "pickaxe", "sell_ore": "collector", "store_ore": "crate", "earn": "bill",
	"clear": "cube", "event": "target", "spin": "slot", "roombot": "roombot", "scoop": "bucket", "buy": "upgrade",
	"jackpot": "slot", "boss_fast": "speed", "ride": "roombot", "trick": "throw", "full": "vacuum", "props": "gear",
	"events_all": "target", "all_ores": "records", "sell": "collector", "store": "crate", "boss": "speed", "claim": "missions"}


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
			t.page = 0
			t.news.leave()
			t._queue(2))
		top.add_child(b)
		if f != feats and all.any(func(m): return m.feat == f and "mission:%d" % int(m.id) in pend):
			NotifDot.on(b)
	var list := all.filter(func(m): return m.feat == feats)
	list.sort_custom(func(a, b): return _rank(a) < _rank(b))
	var rows := []  # [mission ou {} (fait d'armes fermé), clé]
	for m in list:
		rows.append([m, ""])
	if feats:  # missions globales du prochain étage, ou qui n'attendent que leur outil : brouillées
		for id in Missions.cfg().feats:
			if Missions.teased(GameState.journal, id):
				rows.append([{}, id])
	var pages := maxi(1, ceili(rows.size() / float(ROWS)))
	t.page = clampi(t.page, 0, pages - 1)
	var box := VBoxContainer.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	t.content.add_child(box)
	if rows.is_empty():
		UiKit.label(box, t.tr("NO_MISSIONS"), 10, TerminalKit.DIM)
	for r in rows.slice(t.page * ROWS, (t.page + 1) * ROWS):
		if r[0].is_empty():
			_locked(t, box, r[1])
		else:
			TerminalMissionRow.add(t, box, r[0])
	var foot := HBoxContainer.new()
	t.content.add_child(foot)
	var stars := Missions.pinned().size()
	TerminalKit.line(t, "%s %d/%d" % [t.tr("PINNED"), stars, int(Missions.cfg().pins)], foot).modulate = TerminalKit.DIM.lightened(0.3)
	UiKit.icon(foot, "star_full", 12)
	UiKit.spacer(foot)
	TerminalKit.pager(t, foot, t.page, pages, func(p: int) -> void:
		t.page = p
		t._queue(2))


## À réclamer d'abord, puis épinglées, puis les plus avancées.
static func _rank(m: Dictionary) -> float:
	if Missions.done(m):
		return -2.0
	return (-1.0 if m.pin else 0.0) - float(m.n) / maxf(1.0, float(m.goal)) * 0.5


static func _locked(t: Terminal, box: Control, id: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 22
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	UiKit.icon(row, "lock", 14, TerminalKit.LOCKED)
	var c: Dictionary = Missions.cfg().feats[id]
	Scramble.make(row, title(t, {"feat": true, "fid": id, "kind": Missions.feat_kind(id), "goal": int(c.get("goal", 1)), "detail": ""}))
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
		"break", "clear", "event", "spin", "roombot", "scoop", "buy", "sell", "store", "boss", "claim", "ride", "trick", "jackpot":
			return t.tr(key) % int(m.goal)
	return t.tr(key)


static func named(m: Dictionary) -> bool:
	return m.feat and not Missions.cfg().feats.get(m.get("fid", m.kind), {}).has("kind")


## Avancée : « 12/30 », en argent pour « gagner », en secondes pour la balade.
static func count(m: Dictionary) -> String:
	if m.kind == "earn":
		return "%s/%s" % [UiKit.money(m.n), UiKit.money(m.goal)]
	return "%d/%d" % [int(m.n), int(m.goal)]


## Récompense affichée : argent, ou pépites de la pluie (et le reste en argent).
static func reward_text(m: Dictionary) -> String:
	var r := Missions.reward(m)
	var parts := PackedStringArray()
	if r.count > 0:
		parts.append("%d {ore:%s}" % [r.count, r.ore])
	if r.money > 0 or r.count == 0:
		parts.append(UiKit.money(r.money) + " {bill}")
	return " + ".join(parts)
