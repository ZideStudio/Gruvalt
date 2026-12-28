class_name TerminalNeedsStats
extends RefCounted
## Registre › Statistiques › Besoins (TerminalStats) : à gauche, combien de fois chaque besoin a été soulagé (Journal j) ;
## à droite, les records des mini-jeux du lit (records : ceux de la sauvegarde, ou le meilleur de toutes). Brouillé
## (Scramble) tant que la vigilance n'est pas débloquée dans cette sauvegarde.


static func build(t: Terminal, col: Control, j: Journal, records: Dictionary) -> void:
	var open := Needs.unlocked("sleep")
	var sides := TerminalStats.columns(col)
	TerminalKit.title(t, t.tr("STATS_NEEDS").to_upper(), sides[0])
	for id in Needs.IDS:
		TerminalStats.line(t, sides[0], t.tr("STAT_NEED") % [t.tr("NEED_" + id.to_upper()), int(j.totals.get("need_" + id, 0.0))], open)
	TerminalKit.title(t, t.tr("STATS_RECORDS").to_upper(), sides[1])
	for id in SleepGame.IDS:
		TerminalStats.line(t, sides[1], t.tr("STAT_NEED") % [t.tr("SLEEP_" + id.to_upper()), int(records.get(id, 0))], open)
