class_name TerminalHome
extends RefCounted
## Accueil du terminal : six grandes cases sur deux lignes (Améliorations, Prestige, Registre, Missions, Cosmétiques,
## Archives). Une case pas encore ouverte : silhouette noire, nom brouillé, l'étage qui l'ouvre ; Prestige (SOON)
## reste fermée pour l'instant ; une case fermée dans cette édition (Edition.LOCKS) : « version finale ». « Tout marquer
## comme lu » est dans la barre du bas (TerminalNav.foot).

const PAGES := ["upgrades", "prestige", "registry", "missions", "cosmetics", "archives"]
const ICONS := {"upgrades": "upgrade", "prestige": "prestige", "registry": "records", "missions": "missions",
	"cosmetics": "cosmetics", "archives": "archives"}
const NAMES := {"upgrades": "TERM_UPGRADES", "prestige": "TERM_PRESTIGE", "registry": "TERM_REGISTRY",
	"missions": "TERM_MISSIONS", "cosmetics": "TERM_COSMETICS", "archives": "TERM_ARCHIVES"}
## Cases à venir : pas encore de page, jamais ouvertes.
const SOON := ["prestige"]
## Notifications rangées sous chaque case.
const NEWS := {"upgrades": ["up:", "cap:"], "registry": ["page:registry", "ore:", "floor:"],
	"missions": ["page:missions", "mission:"], "cosmetics": ["cos:"], "archives": ["arch:", "guide:"]}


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
		var later := Edition.locked(id)
		var open := not soon and GameState.available(id)
		var name := t.tr(NAMES[id]).to_upper()
		var locked := t.tr("EDITION_LOCKED") if later else t.tr("TERM_SOON") if soon else t.tr("TAB_LOCKED") % Economy.unlock_at(id)[1]
		var sub := _sub(t, id) if open else locked
		var dot := open and pend.any(func(k): return NEWS[id].any(func(p): return k.begins_with(p)))
		t.cue.mark(id, TerminalKit.tile(t, row, ICONS[id], name, sub, open, t.go.bind([id]),
			t.tr(NAMES[id] + "_DESC") if open else t.tr("EDITION_LOCKED_DESC") if later else locked, dot, 40))


## Sous-titre d'une case ouverte : ce qui attend dedans.
static func _sub(t: Terminal, id: String) -> String:
	match id:
		"registry":
			return t.tr("REG_TALLY") % (TerminalOres.tally() + FloorFacts.tally())
		"missions":
			var claim := GameState.journal.missions.filter(func(m): return Missions.done(m)).size()
			var k := FloorMissions.tally()
			return t.tr("MISSIONS_TO_CLAIM") % claim if claim > 0 else t.tr("FLOOR_TALLY") % [Missions.home_floor(), k.x, k.y]
		"archives":
			return t.tr("GUIDE_COUNT") % ArchivesIndex.seen_count()
		"cosmetics":
			var all: int = Cosmetics.lists().reduce(func(n, s): return n + Cosmetics.skins(s).size(), 0)
			return t.tr("COS_COUNT") % [Cosmetics.news_keys().size() + Cosmetics.lists().size(), all]
	return ""
