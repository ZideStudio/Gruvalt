class_name TerminalPrisonStats
extends RefCounted
## Registre › Statistiques › Épreuves (TerminalStats) : nos totaux de toute la partie, toutes phases comprises (Journal) :
## d'abord ceux de chaque étage additionnés, puis les faits notés en jeu ; un fait encore jamais arrivé ne s'affiche
## pas (rien ne trahit ce qui n'est pas encore débloqué).

## [fait noté (Journal.totals), clé du texte] dans l'ordre d'affichage.
const FACTS := [
	["clear", "STAT_CLEARS"], ["store", "STAT_STORED"], ["trial", "STAT_TRIALS"], ["boss", "STAT_BOSSES"],
	["buy", "STAT_BUYS"], ["claim", "STAT_CLAIMS"], ["roombot", "STAT_ROOMBOT"], ["scoop", "STAT_SCOOPED"],
	["spin", "STAT_SPINS"], ["jackpot", "STAT_JACKPOTS"],
]


static func build(t: Terminal, col: Control) -> void:
	var j := GameState.journal
	var all := j.overall()
	TerminalKit.title(t, t.tr("PRISON_GENERAL").to_upper(), col)
	var soft := TerminalPrisonFacts.SOFT
	TerminalPrisonFacts.line(t, col, "  • " + t.tr("STAT_PLAYED") % TerminalPrisonFacts.duration(t, all.t), soft)
	TerminalPrisonFacts.line(t, col, "  • " + t.tr("STAT_BLOCKS") % int(all.b), soft)
	TerminalPrisonFacts.line(t, col, "  • " + t.tr("STAT_SOLD") % int(all.s), soft)
	TerminalPrisonFacts.line(t, col, "  • " + t.tr("STAT_EARNED") % UiKit.money(all.m), soft)
	for f in FACTS:
		var n := int(j.totals.get(f[0], 0.0))
		if n > 0:
			TerminalPrisonFacts.line(t, col, "  • " + t.tr(f[1]) % n, soft)
