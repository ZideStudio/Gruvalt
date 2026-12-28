class_name TerminalPrisonStats
extends RefCounted
## Registre › Statistiques › Épreuves (TerminalStats) : à gauche, les totaux généraux (Journal j : celui de la sauvegarde
## ou de toutes, SaveTotals), toutes phases comprises : ceux de chaque étage additionnés, puis les faits notés en jeu ;
## un fait encore jamais arrivé ne s'affiche pas (rien ne trahit ce qui n'est pas encore débloqué). À droite, les
## épreuves de salle (Journal.trials) : taux de réussite, en tout, seul et en groupe, puis les plus jouées.

const TOP := 5  ## épreuves les plus jouées montrées

## [fait noté (Journal.totals), clé du texte] dans l'ordre d'affichage.
const FACTS := [
	["clear", "STAT_CLEARS"], ["store", "STAT_STORED"], ["trial", "STAT_TRIALS"], ["boss", "STAT_BOSSES"],
	["buy", "STAT_BUYS"], ["claim", "STAT_CLAIMS"], ["roombot", "STAT_ROOMBOT"], ["scoop", "STAT_SCOOPED"],
	["spin", "STAT_SPINS"], ["jackpot", "STAT_JACKPOTS"],
]


static func build(t: Terminal, col: Control, j: Journal) -> void:
	var sides := TerminalStats.columns(col)
	var left := sides[0]
	var all := j.overall()
	TerminalKit.title(t, t.tr("PRISON_GENERAL").to_upper(), left)
	TerminalStats.line(t, left, t.tr("STAT_PLAYED") % TerminalPrisonFacts.duration(t, all.t))
	TerminalStats.line(t, left, t.tr("STAT_BLOCKS") % int(all.b))
	TerminalStats.line(t, left, t.tr("STAT_SOLD") % int(all.s))
	TerminalStats.line(t, left, t.tr("STAT_EARNED") % UiKit.money(all.m))
	for f in FACTS:
		var n := int(j.totals.get(f[0], 0.0))
		if n > 0:
			TerminalStats.line(t, left, t.tr(f[1]) % n)
	_trials(t, sides[1], j)


## Taux de réussite (une ligne n'apparaît qu'une fois jouée), puis les TOP épreuves les plus jouées.
static func _trials(t: Terminal, col: Control, j: Journal) -> void:
	if j.trial_count().x <= 0:
		return
	TerminalKit.title(t, t.tr("STAT_TRIALS_TITLE").to_upper(), col)
	for f in [["", "STAT_WINRATE"], ["p", "STAT_WINRATE_SOLO"], ["gp", "STAT_WINRATE_GROUP"]]:
		var n := j.trial_count(f[0])
		if n.x > 0:
			TerminalStats.line(t, col, t.tr(f[1]) % [roundi(100.0 * n.y / n.x), n.x])
	var kinds := j.trials.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return _played(j, a) > _played(j, b))
	TerminalKit.title(t, t.tr("STAT_MOST_PLAYED").to_upper(), col)
	for k in kinds.slice(0, TOP):
		var e: Dictionary = j.trials[k]
		var n := _played(j, k)
		var won: int = e.w + e.gw
		TerminalStats.line(t, col, t.tr("STAT_TRIAL_PLAYED") % [t.tr(RoomTrial.TITLES.get(k, "TRIAL_TITLE")), n,
			roundi(100.0 * won / maxi(n, 1))])


static func _played(j: Journal, kind: String) -> int:
	return j.trials[kind].p + j.trials[kind].gp
