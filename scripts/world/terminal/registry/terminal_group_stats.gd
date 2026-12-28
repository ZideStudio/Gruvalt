class_name TerminalGroupStats
extends RefCounted
## Registre › Statistiques › Multijoueur (TerminalStats) : ce qu'on a fait en groupe (GroupStats, Journal.group).
## Journal j : celui de la sauvegarde ou de toutes (SaveTotals). Brouillé (Scramble) tant qu'on n'a jamais joué à
## plusieurs. Général à gauche ; épreuves communes à droite (médailles, meilleur adversaire, victime préférée, meilleure
## place par épreuve) ; dessous, meilleurs amis, en tableau trié par temps passé ensemble. Les pseudos (venus du réseau)
## dans des Label simples, jamais en texte à icônes.

const FRIENDS := 10  ## lignes du tableau des meilleurs amis
const DAY := 86400.0
const HEAD := Color(1, 1, 1, 0.5)


static func build(t: Terminal, col: Control, j: Journal) -> void:
	var g := j.group
	var open := g.total("time") > 0.0
	var sides := TerminalStats.columns(col)
	var left := sides[0]
	var right := sides[1]
	TerminalKit.title(t, t.tr("PRISON_GENERAL").to_upper(), left)
	TerminalStats.line(t, left, t.tr("STAT_GROUP_TIME") % TerminalPrisonFacts.duration(t, g.total("time")), open)
	TerminalStats.line(t, left, t.tr("STAT_GROUP_MET") % g.people.size(), open)
	TerminalStats.line(t, left, t.tr("STAT_GROUP_BLOCKS") % int(g.total("blocks")), open)
	TerminalStats.line(t, left, t.tr("STAT_GROUP_MONEY") % UiKit.money(g.total("money")), open)
	TerminalStats.line(t, left, t.tr("STAT_GROUP_HITS") % int(g.total("hits")), open)
	TerminalStats.line(t, left, t.tr("STAT_GROUP_EMOTES") % [int(g.total("emotes")), int(g.total("seen"))], open)
	if not open:
		return
	TerminalKit.title(t, t.tr("GROUP_TRIALS").to_upper(), right)
	if g.total("trials") <= 0.0:
		TerminalStats.line(t, right, t.tr("STAT_GROUP_NO_TRIAL"))
	else:
		TerminalStats.line(t, right, t.tr("STAT_GROUP_PLAYED") % [int(g.total("trials")), int(g.total("won"))])
		TerminalStats.line(t, right, t.tr("STAT_GROUP_PLACES") % [int(g.total("first")), int(g.total("podium"))])
		var medals := PackedStringArray()
		for k in 3:
			medals.append("{medal:%d} %d" % [k + 1, int(g.total(["first", "second", "third"][k]))])
		TerminalStats.line(t, right, t.tr("STAT_MEDALS") % "   ".join(medals))
		var avg := ("%.1f" % g.average()).replace(".", t.tr("DECIMAL_SEP"))
		TerminalStats.line(t, right, t.tr("STAT_GROUP_AVERAGE") % avg)
		for f in [["l", "STAT_GROUP_RIVAL"], ["w", "STAT_GROUP_VICTIM"]]:
			var id := g.most(f[0])
			if not id.is_empty():
				_plain(right, t.tr(f[1]) % [_name(t, g.people[id]), int(g.people[id][f[0]])])
		for kind in Trials.KINDS:
			if g.best.has(kind):
				TerminalStats.line(t, right, t.tr("STAT_GROUP_BEST") % [t.tr(RoomTrial.TITLES.get(kind, "TRIAL_TITLE")), int(g.best[kind])])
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
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
