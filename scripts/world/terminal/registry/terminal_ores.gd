class_name TerminalOres
extends RefCounted
## Registre › Pépites (Terminal) : une case par pépite (minerais du plus commun au plus rare, puis la rouge et la dorée (« golden »)
## des boss), trouvée ou en silhouette au nom brouillé ; cliquée, sa fiche : la pépite qui tourne (NuggetView) à
## gauche, à droite ce qu'on en sait (description, valeur, coups, où la trouver, parmi les étages découverts). Celle qui
## rapporte le plus aux cours du moment porte la pastille « vente recommandée » (SaleBadge).

const BOSS := ["red", "golden"]  # pas "gold" : c'est déjà un minerai
const GOLD := Color(0.95, 0.72, 0.2)
const COLUMNS := 5


static func ids() -> Array:
	return Economy.base.materials.keys() + BOSS


static func color(id: String) -> Color:
	match id:
		"red":
			return BossNubs.RED
		"golden":
			return GOLD
	return Economy.color(id)


static func name(t: Node, id: String) -> String:
	match id:
		"red":
			return t.tr("NUB_RED")
		"golden":
			return t.tr("NUB_GOLD")
	return t.tr(Economy.base.materials[id].name)


static func found(id: String) -> bool:
	return GameState.journal.has("ore:" + id)


## [pépites trouvées, pépites en tout].
static func tally() -> Array:
	return [ids().filter(func(id): return found(id)).size(), ids().size()]


static func build(t: Terminal) -> void:
	if t.path.size() > 2 and found(t.path[2]):
		_detail(t, t.path[2])
		return
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	t.content.add_child(grid)
	var best := SaleBadge.advice()
	for id in ids():
		var open := found(id)
		var nm := name(t, id)  # sur deux lignes pour les pépites des boss
		var sold: bool = open and id == best.get("ore", "")
		var b := TerminalKit.tile(t, grid, "ore:" + id, nm, "", open, t.go.bind(["registry", "ores", id]),
			(nm.replace("\n", " ").to_upper() if open else t.tr("ORE_UNKNOWN")) + (" · " + t.tr("BEST_SALE") if sold else ""),
			open and GameState.journal.news("ore:" + id), 30)
		if sold:
			SaleBadge.tag(t, b.get_child(0), 8)  # sous son nom


static func _detail(t: Terminal, id: String) -> void:
	t.news.see("ore:" + id)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	t.content.add_child(row)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", TerminalKit.box())
	frame.custom_minimum_size = Vector2(150, 0)
	row.add_child(frame)
	frame.add_child(NuggetView.make(t.world, id))
	var col := TerminalKit.scroller(row, 3)  # la liste des étages peut être longue : elle défile
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	TerminalKit.title(t, name(t, id).replace("\n", " ").to_upper(), head)
	var best := SaleBadge.advice()
	if id == best.get("ore", ""):
		SaleBadge.tag(t, head)
		SaleBadge.on_ore(t, col, best)
	UiKit.flow(col, t.tr("ORE_DESC_" + id.to_upper()), 9, TerminalKit.TEXT)
	match id:
		"red":
			TerminalKit.line(t, t.tr("ORE_UNSELLABLE"), col)
			TerminalKit.line(t, t.tr("NUB_RED_HITS"), col)
		"golden":
			TerminalKit.line(t, t.tr("ORE_UNSELLABLE"), col)
			TerminalKit.line(t, t.tr("NUB_GOLD_TIME") % int(FloorFacts.root(2).get("gold_time", 0)), col)
		_:
			TerminalKit.line(t, t.tr("ORE_VALUE") % UiKit.money(Economy.fragment_value(id, 0)), col)
			TerminalKit.line(t, t.tr("ORE_HITS") % Economy.hits_needed(id, GameState.pickaxe), col)
	_where(t, col, id)


## Ce que l'étage f de la phase p donne de cette pépite, en texte : la part du minerai parmi ceux de l'étage, ou les
## pépites rouges (dorées) par face de son boss ; vide s'il n'en donne pas.
static func _share(t: Terminal, id: String, p: int, f: int) -> String:
	var root := FloorFacts.root(p)
	if id in BOSS:
		var boss: Dictionary = root.get("bosses", {}).get(str(f), {})
		var n := int(boss.get("nubs" if id == "red" else "gold", 0))
		return t.tr("NUB_PER_FACE") % n if n > 0 else ""
	var ores: Dictionary = root.floors.get(str(f), {}).get("ores", {})
	if not ores.has(id):
		return ""
	var total := 0.0
	for m in ores:
		total += float(ores[m])
	return "%d %%" % maxi(1, roundi(100.0 * float(ores[id]) / total))


## Où la trouver dans la phase en cours : un étage découvert par ligne, avec sa part ; les étages pas encore
## découverts qui en donnent se résument en une phrase.
static func _where(t: Terminal, col: Control, id: String) -> void:
	TerminalKit.line(t, t.tr("ORE_WHERE"), col)
	var p := GameState.phase
	var unknown := false
	var any := false
	for f in FloorFacts.floors_of(p):
		var share := _share(t, id, p, f)
		if share.is_empty():
			continue
		if FloorFacts.is_discovered(p, f):
			TerminalKit.line(t, "  • " + t.tr("ORE_FLOOR") % [f, share], col).modulate = TerminalKit.DIM.lightened(0.3)
			any = true
		else:
			unknown = true
	if unknown:
		TerminalKit.line(t, t.tr("ORE_WHERE_MORE"), col).modulate = TerminalKit.DIM
	elif not any:
		TerminalKit.line(t, t.tr("ORE_WHERE_NONE"), col).modulate = TerminalKit.DIM
