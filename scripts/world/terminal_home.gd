class_name TerminalHome
extends RefCounted
## Accueil du terminal : quatre grandes cases (Améliorations, Registre, Missions, Tutoriels). Une case pas encore
## ouverte : silhouette noire, nom brouillé, l'étage qui l'ouvre. En bas, « Tout marquer comme lu » efface les pastilles.

const PAGES := ["upgrades", "registry", "missions", "guide"]
const ICONS := {"upgrades": "upgrade", "registry": "records", "missions": "missions", "guide": "guide"}
const NAMES := {"upgrades": "TERM_UPGRADES", "registry": "TERM_REGISTRY", "missions": "TERM_MISSIONS", "guide": "TERM_GUIDE"}
## Notifications rangées sous chaque case.
const NEWS := {"upgrades": ["up:", "cap:"], "registry": ["page:registry", "ore:", "floor:"],
	"missions": ["page:missions", "mission:"], "guide": ["guide:"]}


static func build(t: Terminal) -> void:
	var pend := TerminalNews.pending()
	var row := GridContainer.new()  # deux lignes, deux colonnes
	row.columns = 2
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.content.add_child(row)
	for id in PAGES:
		var open := GameState.available(id)
		var name := t.tr(NAMES[id]).to_upper()
		var sub := _sub(t, id) if open else t.tr("TAB_LOCKED") % Economy.unlock_at(id)[1]
		var dot := open and pend.any(func(k): return NEWS[id].any(func(p): return k.begins_with(p)))
		t.cue.mark(id, TerminalKit.tile(t, row, ICONS[id], name, sub, open, t.go.bind([id]),
			t.tr(NAMES[id] + "_DESC") if open else t.tr("TAB_LOCKED") % Economy.unlock_at(id)[1], dot, 40))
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
	return ""
