class_name TerminalGroupStats
extends RefCounted
## Registre › Statistiques › Multijoueur (TerminalStats) : ce qu'on a fait en groupe (GroupStats, Journal.group).
## Brouillé (Scramble) tant qu'on n'a jamais joué à plusieurs. Général ; épreuves communes (meilleur adversaire,
## victime préférée, meilleure place par épreuve) ; meilleurs amis, en tableau trié par temps passé ensemble. Les
## pseudos (venus du réseau) dans des Label simples, jamais en texte à icônes.

const FRIENDS := 10  ## lignes du tableau des meilleurs amis
const DAY := 86400.0
const HEAD := Color(1, 1, 1, 0.5)


static func build(t: Terminal, col: Control) -> void:
	var g := GameState.journal.group
	var open := g.total("time") > 0.0
	TerminalKit.title(t, t.tr("PRISON_GENERAL").to_upper(), col)
	_line(t, col, t.tr("STAT_GROUP_TIME") % TerminalPrisonFacts.duration(t, g.total("time")), open)
	_line(t, col, t.tr("STAT_GROUP_MET") % g.people.size(), open)
	_line(t, col, t.tr("STAT_GROUP_BLOCKS") % int(g.total("blocks")), open)
	_line(t, col, t.tr("STAT_GROUP_MONEY") % UiKit.money(g.total("money")), open)
	_line(t, col, t.tr("STAT_GROUP_HITS") % int(g.total("hits")), open)
	_line(t, col, t.tr("STAT_GROUP_EMOTES") % [int(g.total("emotes")), int(g.total("seen"))], open)
	if not open:
		return
	TerminalKit.title(t, t.tr("GROUP_TRIALS").to_upper(), col)
	if g.total("trials") <= 0.0:
		_line(t, col, t.tr("STAT_GROUP_NO_TRIAL"), true)
	else:
		_line(t, col, t.tr("STAT_GROUP_PLAYED") % [int(g.total("trials")), int(g.total("won"))], true)
		_line(t, col, t.tr("STAT_GROUP_PLACES") % [int(g.total("first")), int(g.total("podium"))], true)
		var avg := ("%.1f" % g.average()).replace(".", t.tr("DECIMAL_SEP"))
		_line(t, col, t.tr("STAT_GROUP_AVERAGE") % avg, true)
		for f in [["l", "STAT_GROUP_RIVAL"], ["w", "STAT_GROUP_VICTIM"]]:
			var id := g.most(f[0])
			if not id.is_empty():
				_plain(col, "  • " + t.tr(f[1]) % [_name(t, g.people[id]), int(g.people[id][f[0]])])
		for kind in Trials.KINDS:
			if g.best.has(kind):
				_line(t, col, t.tr("STAT_GROUP_BEST") % [t.tr(RoomTrial.TITLES.get(kind, "TRIAL_TITLE")), int(g.best[kind])], true)
	TerminalKit.title(t, t.tr("GROUP_FRIENDS").to_upper(), col)
	_friends(t, col, g)


## Le tableau : pseudo, temps ensemble, épreuves communes ensemble, gagnés / perdus contre lui, dernière fois.
static func _friends(t: Terminal, col: Control, g: GroupStats) -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 1)
	col.add_child(grid)
	for key in ["GROUP_COL_NAME", "GROUP_COL_TIME", "GROUP_COL_TRIALS", "GROUP_COL_DUELS", "GROUP_COL_LAST"]:
		_cell(grid, t.tr(key).to_upper(), HEAD)
	var now := Time.get_unix_time_from_system()
	for id in g.friends().slice(0, FRIENDS):
		var p: Dictionary = g.people[id]
		var who := _cell(grid, _name(t, p), Color.WHITE)
		who.custom_minimum_size.x = 150
		who.clip_text = true
		_cell(grid, TerminalPrisonFacts.duration(t, p.t), TerminalPrisonFacts.SOFT)
		_cell(grid, str(int(p.c)), TerminalPrisonFacts.SOFT)
		_cell(grid, "%d / %d" % [int(p.w), int(p.l)], TerminalPrisonFacts.SOFT)
		var days := floori((now - float(p.d)) / DAY)
		_cell(grid, t.tr("GROUP_TODAY") if days <= 0 else t.tr("GROUP_DAYS_AGO") % days, TerminalPrisonFacts.SOFT)


## Pseudo gardé (déjà passé par SafeText), sinon « ? ».
static func _name(_t: Terminal, p: Dictionary) -> String:
	return str(p.n) if not str(p.n).is_empty() else "?"


static func _cell(grid: GridContainer, text: String, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.modulate = c
	grid.add_child(l)
	return l


## Ligne de texte simple (pseudo compris) : un Label, jamais lu comme texte à icônes.
static func _plain(col: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.modulate = TerminalPrisonFacts.SOFT
	col.add_child(l)


static func _line(t: Terminal, col: Control, text: String, open: bool) -> void:
	if open:
		TerminalPrisonFacts.line(t, col, "  • " + text, TerminalPrisonFacts.SOFT)
	else:
		Scramble.make(col, "  • " + text, 12)
