class_name TerminalStats
extends RefCounted
## Registre › Statistiques (Terminal) : nos totaux de toute la partie, en trois onglets. Épreuves : les totaux
## généraux (TerminalPrisonStats) ; Besoins : la gestion des besoins vitaux, malus et records des mini-jeux du lit
## (TerminalNeedsStats), brouillés tant que le sommeil n'est pas débloqué ; Multijoueur : ce qu'on a fait en groupe
## (TerminalGroupStats), brouillé tant qu'on n'a jamais joué à plusieurs.

## Onglet (Terminal.sub) -> son titre.
const TABS := {"": "STATS_TRIALS", "needs": "STATS_NEEDS", "group": "STATS_GROUP"}


static func build(t: Terminal) -> void:
	var tab: String = t.sub if TABS.has(t.sub) else ""
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	t.content.add_child(top)
	for k: String in TABS:
		var b := Button.new()
		b.text = " %s " % t.tr(TABS[k]).to_upper()
		b.modulate = Color.WHITE if k == tab else Color(1, 1, 1, 0.6)
		b.pressed.connect(func() -> void:
			t.sub = k
			t._queue(2))
		top.add_child(b)
	t.tail = t.tr(TABS[tab]).to_upper()
	var col := TerminalKit.scroller(t.content)
	match tab:
		"needs":
			TerminalNeedsStats.build(t, col)
		"group":
			TerminalGroupStats.build(t, col)
		_:
			TerminalPrisonStats.build(t, col)
