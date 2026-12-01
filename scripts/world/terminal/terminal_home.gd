class_name TerminalHome
extends RefCounted
## Accueil du terminal : six grandes cases sur deux lignes (Améliorations, Prestige, Registre, Missions, Cosmétiques,
## Tutoriels). Une case pas encore ouverte : silhouette noire, nom brouillé, l'étage qui l'ouvre ; Prestige (SOON)
## reste fermée pour l'instant. En bas, « Tout marquer comme lu » efface les pastilles.

const PAGES := ["upgrades", "prestige", "registry", "missions", "cosmetics", "guide"]
const ICONS := {"upgrades": "upgrade", "prestige": "prestige", "registry": "records", "missions": "missions",
	"cosmetics": "cosmetics", "guide": "guide"}
const NAMES := {"upgrades": "TERM_UPGRADES", "prestige": "TERM_PRESTIGE", "registry": "TERM_REGISTRY",
	"missions": "TERM_MISSIONS", "cosmetics": "TERM_COSMETICS", "guide": "TERM_GUIDE"}
## Cases à venir : pas encore de page, jamais ouvertes.
const SOON := ["prestige"]
## Notifications rangées sous chaque case.
const NEWS := {"upgrades": ["up:", "cap:"], "registry": ["page:registry", "ore:", "floor:"],
	"missions": ["page:missions", "mission:"], "cosmetics": ["cos:"], "guide": ["guide:"]}


static func build(t: Terminal) -> void:
	var pend := TerminalNews.pending()
	var row := GridContainer.new()  # deux lignes, trois colonnes
	row.columns = 3
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.content.add_child(row)
	for id in PAGES:
		var soon: bool = id in SOON
		var open := not soon and GameState.available(id)
		var name := t.tr(NAMES[id]).to_upper()
		var locked := t.tr("TERM_SOON") if soon else t.tr("TAB_LOCKED") % Economy.unlock_at(id)[1]
		var sub := _sub(t, id) if open else locked
		var dot := open and pend.any(func(k): return NEWS[id].any(func(p): return k.begins_with(p)))
		t.cue.mark(id, TerminalKit.tile(t, row, ICONS[id], name, sub, open, t.go.bind([id]),
			t.tr(NAMES[id] + "_DESC") if open else locked, dot, 40))
	var foot := HBoxContainer.new()
	foot.custom_minimum_size.y = 18
	t.content.add_child(foot)
	UiKit.spacer(foot)
	if not pend.is_empty():
		var ack := Button.new()
		ack.text = " %s " % t.tr("ACK_ALL")
		ack.pressed.connect(func() -> void:
			TerminalNews.ack_all()
			t.world.sfx.ui("upgrade", -14.0)
			t.refresh_alert()
			t._queue(2))
		foot.add_child(ack)
		t.describe(ack, t.tr("ACK_ALL_DESC"))


## Sous-titre d'une case ouverte : ce qui attend dedans.
static func _sub(t: Terminal, id: String) -> String:
	match id:
		"registry":
			return t.tr("REG_TALLY") % (TerminalOres.tally() + FloorFacts.tally())
		"missions":
			var claim := GameState.journal.missions.filter(func(m): return Missions.done(m)).size()
			return t.tr("MISSIONS_TO_CLAIM") % claim if claim > 0 else t.tr("MISSIONS_OPEN") % GameState.journal.missions.size()
		"guide":
			return t.tr("GUIDE_COUNT") % TerminalGuide.seen_count()
		"cosmetics":
			var all: int = Cosmetics.lists().reduce(func(n, s): return n + Cosmetics.skins(s).size(), 0)
			return t.tr("COS_COUNT") % [Cosmetics.news_keys().size() + Cosmetics.lists().size(), all]
	return ""
