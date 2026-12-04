class_name TerminalStats
extends RefCounted
## Registre › Statistiques (Terminal) : nos totaux de toute la partie, en deux onglets. Épreuves : les totaux
## généraux (TerminalPrisonStats) ; Besoins : la gestion des besoins vitaux, malus et records des mini-jeux du lit
## (TerminalNeedsStats), brouillés tant que le sommeil n'est pas débloqué.


static func build(t: Terminal) -> void:
	var needs := t.sub == "needs"
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	t.content.add_child(top)
	for n in [false, true]:
		var b := Button.new()
		b.text = " %s " % t.tr("STATS_NEEDS" if n else "STATS_TRIALS").to_upper()
		b.modulate = Color.WHITE if n == needs else Color(1, 1, 1, 0.6)
		b.pressed.connect(func() -> void:
			t.sub = "needs" if n else ""
			t._queue(2))
		top.add_child(b)
	t.tail = t.tr("STATS_NEEDS" if needs else "STATS_TRIALS").to_upper()
	var col := TerminalKit.scroller(t.content)
	if needs:
		TerminalNeedsStats.build(t, col)
	else:
		TerminalPrisonStats.build(t, col)
