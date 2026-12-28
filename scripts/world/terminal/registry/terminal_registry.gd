class_name TerminalRegistry
extends RefCounted
## Registre du terminal (débloqué au -9 de la phase 1) : quatre cases, Pépites (TerminalOres), Prison
## (TerminalPrison), chacune avec son compte de ce qui est trouvé, Statistiques (TerminalStats) et Carrière
## (TerminalCareer : les dernières épreuves).


static func build(t: Terminal) -> void:
	if t.path.size() > 1:
		if t.path[1] == "ores":
			TerminalOres.build(t)
		elif t.path[1] == "stats":
			TerminalStats.build(t)
		elif t.path[1] == "career":
			TerminalCareer.build(t)
		else:
			TerminalPrison.build(t)
		return
	t.news.see("page:registry")
	var pend := TerminalNews.pending(["ore:", "floor:"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.content.add_child(row)
	var ores := TerminalOres.tally()
	TerminalKit.tile(t, row, "ore:cobalt", t.tr("REG_ORES").to_upper(), "%d/%d" % ores, true,
		t.go.bind(["registry", "ores"]), t.tr("REG_ORES_DESC"), pend.any(func(k): return k.begins_with("ore:")), 48)
	TerminalKit.tile(t, row, "lock", t.tr("REG_PRISON").to_upper(), "%d/%d" % FloorFacts.tally(), true,
		t.go.bind(["registry", "prison"]), t.tr("REG_PRISON_DESC"), pend.any(func(k): return k.begins_with("floor:")), 48)
	TerminalKit.tile(t, row, "stats", t.tr("REG_STATS").to_upper(), "", true,
		t.go.bind(["registry", "stats"]), t.tr("REG_STATS_DESC"), false, 48)
	TerminalKit.tile(t, row, "multi", t.tr("REG_CAREER").to_upper(), "", true,
		t.go.bind(["registry", "career"]), t.tr("REG_CAREER_DESC"), false, 48)
