class_name TerminalNeedsStats
extends RefCounted
## Registre › Statistiques › Besoins : combien de fois chaque besoin a été soulagé, puis les records des mini-jeux
## du lit (GameState.records). Brouillé (Scramble) tant que la vigilance n'est pas débloquée.


static func build(t: Terminal, col: Control) -> void:
	var open := Needs.unlocked("sleep")
	TerminalKit.title(t, t.tr("STATS_NEEDS").to_upper(), col)
	for id in Needs.IDS:
		_line(t, col, "  • " + t.tr("STAT_NEED") % [t.tr("NEED_" + id.to_upper()), int(GameState.journal.totals.get("need_" + id, 0.0))], open)
	TerminalKit.title(t, t.tr("STATS_RECORDS").to_upper(), col)
	for id in SleepGame.IDS:
		_line(t, col, "  • " + t.tr("STAT_NEED") % [t.tr("SLEEP_" + id.to_upper()), int(GameState.records.get(id, 0))], open)


static func _line(t: Terminal, col: Control, text: String, open: bool) -> void:
	if open:
		TerminalPrisonFacts.line(t, col, text, TerminalPrisonFacts.SOFT)
	else:
		Scramble.make(col, text, 12)
