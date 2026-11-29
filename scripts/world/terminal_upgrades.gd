class_name TerminalUpgrades
extends RefCounted
## Page Améliorations du terminal : la rangée d'onglets (gants, pioche, seau, aspirateur, inventaire, machine à sous,
## Roombot, collecteur, extracteur ; les ouverts, plus le prochain, grisé, s'il est de cette phase), puis le contenu
## de l'onglet choisi (TerminalTabs). Pastille sur un onglet tout juste ouvert ou dont un plafond s'est relevé.

const TAB_W := 46  # les neuf onglets tiennent sur la largeur de l'écran, sans flèches
const TABS := ["glove", "pickaxe", "bucket", "vacuum", "backpack", "slot", "roombot", "collector", "extractor"]
const ICONS := {"glove": "glove", "pickaxe": "pickaxe", "bucket": "bucket", "vacuum": "vacuum", "backpack": "bag", "slot": "slot",
	"roombot": "roombot", "collector": "collector", "extractor": "extractor"}
const TAB_NAMES := {"glove": "GLOVES", "pickaxe": "PICKAXE", "bucket": "BUCKET", "vacuum": "VACUUM", "backpack": "BACKPACK",
	"slot": "SLOT_MACHINE", "roombot": "ROOMBOT", "collector": "COLLECTOR", "extractor": "EXTRACTOR"}
## Améliorations de chaque onglet : leurs plafonds relevés allument sa pastille.
const ROWS := {"glove": ["grab", "grab_assist"], "pickaxe": ["pick", "swing"], "bucket": ["bucket", "bucket_size"],
	"vacuum": ["vacuum", "suction", "range", "send", "throw_range"], "backpack": ["backpack", "backpack_size"],
	"slot": ["slot", "slot_speed", "slot_bet", "slot_heat"],
	"roombot": ["roombot", "roombot_count", "roombot_size", "roombot_speed", "roombot_brain"],
	"collector": ["collector_size", "collector_power"], "extractor": ["extractor"]}
## Onglets qui affichent des pépites (inventaire, stockage, coûts en pépites) : reconstruits quand elles changent.
const SHOWS_ITEMS := ["glove", "pickaxe", "bucket", "vacuum", "backpack", "slot", "roombot"]


## Onglets affichés : ceux qui sont ouverts, plus le prochain à se débloquer (grisé), s'il est de cette phase.
static func shown() -> Array:
	var out := []
	for id in TABS:
		if Economy.unlock_at(id)[0] > GameState.phase:
			break
		out.append(id)
		if not GameState.available(id):
			break
	return out


static func build(t: Terminal) -> void:
	var tabs := shown()
	if not GameState.available(t.tab) or not t.tab in tabs:
		t.tab = "glove"
	t.tail = t.tr(TAB_NAMES[t.tab]).to_upper()
	# Vu en entrant : l'onglet et les plafonds de ses améliorations (ses lignes en gardent la pastille).
	t.news.see("up:" + t.tab)
	for id in ROWS[t.tab]:
		t.news.see("cap:" + id, GameState.cap(id))
	var pend := TerminalNews.pending(["up:", "cap:"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	t.content.add_child(row)
	for id in tabs:
		var b := Button.new()
		b.custom_minimum_size = Vector2(TAB_W, 28)
		b.pressed.connect(func() -> void:
			t.tab = id
			t.news.leave()
			t._queue(2))
		var icon := Icon.new(ICONS[id])
		b.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var open := GameState.available(id)
		b.disabled = not open
		b.modulate = Color(1, 1, 1, 1.0 if t.tab == id else 0.6) if open else Color(0.45, 0.45, 0.5)
		row.add_child(b)
		t.cue.mark("tab:" + id, b)
		t.describe(b, t.tr(TAB_NAMES[id]).to_upper() if open else t.tr("TAB_LOCKED") % Economy.unlock_at(id)[1])
		if open and id != t.tab and _news(id, pend):
			NotifDot.on(b)
	TerminalTabs.build(t, t.tab)
	TerminalRow.align(t)


## Onglet tout juste ouvert, ou dont un plafond s'est relevé.
static func _news(id: String, pend: Array) -> bool:
	return "up:" + id in pend or ROWS[id].any(func(r): return "cap:" + r in pend)
