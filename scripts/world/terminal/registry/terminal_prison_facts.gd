class_name TerminalPrisonFacts
extends RefCounted
## Fiche d'un étage du Registre (TerminalPrison) : titre, puis ce qu'on en sait (FloorFacts), ou, pas encore découvert,
## « informations non récoltées » sur des lignes brouillées.

const SOFT := Color(0.75, 0.88, 1, 0.85)


static func build(t: Terminal, col: Control, p: int, f: int) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	TerminalKit.title(t, (t.tr("SURFACE_NAME") if f == 0 else t.tr("FLOOR_N") % f).to_upper(), head)
	var sold := p == GameState.phase and f == SaleBadge.floor_num()
	if sold:
		SaleBadge.tag(t, head)
	if not FloorFacts.is_discovered(p, f):
		UiKit.label(col, t.tr("FLOOR_UNKNOWN"), 10, Color(1, 0.75, 0.4))
		for k in 4:
			Scramble.make(col, "%d-%d-%s" % [p, f, "x".repeat(18 + k * 7)], 10)
		return
	if f == 0:
		UiKit.flow(col, t.tr("SURFACE_DESC"), 9, SOFT)
		return
	var d := FloorFacts.of(p, f)
	if p == GameState.phase and f == GameState.floor_num:
		line(t, col, t.tr("YOU_ARE_HERE"), Color(0.45, 0.95, 0.5))
	if sold:
		SaleBadge.on_floor(t, col, SaleBadge.advice())
	var layers := t.tr("LAYERS_%d" % d.layers)
	line(t, col, t.tr("FLOOR_GRID") % [d.grid, d.grid, d.blocks, layers])
	var ores := PackedStringArray()
	var total := 0.0
	for m in d.ores:
		total += float(d.ores[m])
	for m in d.ores:
		ores.append("{ore:%s}\u00a0%d\u00a0%%" % [m, roundi(100.0 * float(d.ores[m]) / maxf(total, 0.001))])  # insécables : un minerai ne se coupe pas
	UiKit.flow(col, t.tr("FLOOR_ORES") + "  " + "  ".join(ores), 10, Color.WHITE)
	if d.boss:
		line(t, col, t.tr("FLOOR_BOSS") % [d.time, d.rounds, d.nubs, d.size], Color(1, 0.6, 0.55))
		if d.frenzy > 0:
			line(t, col, t.tr("FLOOR_FRENZY") % [d.thrown, d.frenzy], Color(1, 0.6, 0.55))
		if d.gold > 0:
			line(t, col, t.tr("FLOOR_GOLD") % d.gold, TerminalOres.GOLD)
	if not d.kinds.is_empty():  # une épreuve par ligne
		line(t, col, t.tr("FLOOR_TRIALS") % d.trial)
		for k in d.kinds:
			line(t, col, "  • " + t.tr("TRIAL_NAME_" + str(k).to_upper()), SOFT)
	if d.last:
		line(t, col, t.tr("FLOOR_NEXT_SURFACE"))
	elif d.boss:
		line(t, col, t.tr("FLOOR_NEXT_BOSS"))
	elif d.price > 0:
		line(t, col, t.tr("FLOOR_NEXT") % UiKit.money(d.price))
	if not d.unlocks.is_empty():
		line(t, col, t.tr("FLOOR_UNLOCKS"), Color(1, 0.85, 0.45))
		for u in d.unlocks:
			line(t, col, "  • " + t.tr(u[0]) + ("" if u[1].is_empty() else " " + t.tr("CAP_LEVEL") % int(u[1])), SOFT)
	var s := GameState.journal.floor_stats(p, f)
	if s.b > 0 or s.t > 0.0:  # nos chiffres à cet étage
		line(t, col, t.tr("FLOOR_STATS"))
		line(t, col, "  • " + t.tr("STAT_BLOCKS") % int(s.b), SOFT)
		line(t, col, "  • " + t.tr("STAT_SOLD") % int(s.s), SOFT)
		line(t, col, "  • " + t.tr("STAT_EARNED") % UiKit.money(s.m), SOFT)
		line(t, col, "  • " + t.tr("STAT_TIME") % duration(t, s.t), SOFT)


static func line(t: Terminal, col: Control, text: String, c := Color.WHITE) -> void:
	var l := TerminalKit.line(t, text, col)
	l.modulate = c


## « 1 h 05 », « 12 min », « 40 s ».
static func duration(t: Terminal, sec: float) -> String:
	var s := int(sec)
	if s >= 3600:
		return t.tr("TIME_HM") % [s / 3600, (s % 3600) / 60]
	if s >= 60:
		return t.tr("TIME_M") % (s / 60)
	return t.tr("TIME_S") % s
