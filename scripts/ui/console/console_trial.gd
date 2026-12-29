class_name ConsoleTrial
extends RefCounted
## Console : épreuves (Trials). `trial [type] [niveau] [morceau d'Écho]` : au hasard et au niveau de l'étage par défaut ;
## `trial frenzy [niveau]` : une frénésie de salle (TrialFrenzy) ; `trial group [type|frenzy] [niveau] [participants]` :
## épreuve commune ou frénésie imposée à tout le groupe, au même niveau ; hors groupe, avec de faux participants
## (TrialBots), et l'hologramme de test (holo) y entre.

const HELP := "trial [moves|colors|fill|pressure|targets|dino|rain|freeze|anomaly|echo|lasers|flight|gas|stealth|flood|sort|cube|frenzy] [niveau] · trial group [type|frenzy] [niveau] [participants]"


static func run(w: MineFloor, args: PackedStringArray) -> String:
	if args.size() > 1 and args[1] == "group":
		return _group(w, args.slice(2))
	var kind := ""
	var level := maxi(Economy.trial_level(w.level_floor), 1)
	var song := 0
	var ints := 0
	for a in args.slice(1):
		if not a.is_valid_int():
			kind = a
		elif ints == 0:
			level = a.to_int()
			ints = 1
		else:
			song = a.to_int()
	level = clampi(level, 1, 3)
	var frenzy := kind == "frenzy"
	var err := w.trials.frenzy.force(level) if frenzy else w.trials.start(kind, level, song)
	if not err.is_empty():
		return err
	return "%s %s, niveau %d" % ["Frénésie : d'abord" if frenzy else "Épreuve", w.trials.last, level] \
		+ (", morceau %d" % song if song > 0 else "")


static func _group(w: MineFloor, args: PackedStringArray) -> String:
	var first := ""
	var level := 0
	var bots := 0  # seul : nombre de faux participants (sinon 2 à TrialBots.MAX)
	for a in args:
		if a.is_valid_int() and level > 0:
			bots = clampi(a.to_int(), 2, Seating.MAX - 1)
		elif a.is_valid_int():
			level = clampi(a.to_int(), 1, 3)
		else:
			first = a
	var frenzy := first == "frenzy"
	var err := w.trials.sync.trigger("" if frenzy else first, level, true, bots, frenzy)
	if not err.is_empty():
		return err
	var to := "imposée à tout le groupe" if w.trials.sync.active() else "seul, faux participants (holo : hologramme)"
	return "%s : %s, niveau %d, %s" % ["Frénésie commune, d'abord" if frenzy else "Épreuve commune", w.trials.last,
		w.trials.current.level, to]
