class_name Missions
extends RefCounted
## Missions (onglet du terminal, débloqué au -4 de la phase 1 ; réglages : balance.json « missions »). Deux familles,
## rangées dans le carnet (Journal.missions) :
## - contrats : à chaque nouvel étage atteint, per_floor contrats tirés parmi ceux qui ont un sens à cet étage
##   (outil acheté, épreuves possibles), quantités selon l'avancée ; les non finis restent, au-delà de open_max le plus
##   ancien non épinglé s'en va ;
## - missions globales (« feats » : id -> genre, but, difficulté tier, étage d'ouverture from, prérequis needs, group :
##   seulement pour qui a déjà joué en groupe) : une
##   fois chacune, ouvertes quelques-unes à chaque étage atteint, valables partout ensuite. Récompense fixe selon leur
##   difficulté (feat_rewards) : un peu d'argent pour les faciles, des pépites de plus en plus rares pour les dures.
## Progression : Journal.record (ce qui se passe en jeu). Contrats : récompense calculée à la réclamation, part share
## du prix du prochain étage à débloquer : argent, ou pépites du minerai le plus rare croisé ; le reste en argent.
## Pépites : expulsées par la zone de livraison (Dispenser).


static func cfg() -> Dictionary:
	return Economy.base.missions


## Avancée globale, pour les quantités : étages gravis depuis le fond de la phase 1, chaque phase en ajoutant.
static func depth() -> int:
	var k := 0
	for p in range(1, GameState.phase):
		k += FloorFacts.floors_of(p).size()
	return k + GameState.max_floor - int(Economy.data.floor_min)


## Arrivée sur un étage (MineFloor) : contrats du nouvel étage atteint, faits d'armes qui s'ouvrent.
static func arrive() -> void:
	if not GameState.available("missions") or Economy.is_surface(GameState.max_floor):
		return
	var j := GameState.journal
	var key := "missions:%d:%d" % [GameState.phase, GameState.max_floor]
	if not j.has(key):
		j.found[key] = true
		j.claimed.clear()  # nouveaux contrats : ceux de l'étage d'avant ne se revoient plus
		var pool := _eligible()
		pool.shuffle()
		for kind in pool.slice(0, int(cfg().per_floor)):
			_add(j, kind)
		_trim(j)
	open_feats(j)
	j.changed.emit()


## Contrats qui ont un sens maintenant.
static func _eligible() -> Array:
	var out := []
	for kind in cfg().contracts:
		var c: Dictionary = cfg().contracts[kind]
		if c.has("needs") and GameState.level(c.needs) <= 0:
			continue
		if kind == "trial" and Economy.trial_level(GameState.max_floor) <= 0:
			continue
		if kind.ends_with("_ore") and _ores().is_empty():
			continue
		if GameState.journal.missions.any(func(m): return m.kind == kind and not m.feat):
			continue  # pas deux contrats du même genre à la fois
		out.append(kind)
	return out


## Minerais de l'étage atteint (hors pierre, s'il y en a d'autres).
static func _ores() -> Array:
	var ores: Array = Economy.floor_spec(GameState.max_floor).ores.keys()
	var rare := ores.filter(func(m): return m != "stone")
	return rare if not rare.is_empty() else ores


## Nouveau contrat : quantité selon l'avancée (ou part du prix du prochain étage), argent ou pépites au hasard.
static func _add(j: Journal, kind: String) -> void:
	var c: Dictionary = cfg().contracts[kind]
	var goal := 0
	if c.has("share"):
		goal = int(Economy.round_down(next_price() * float(c.share)))
	else:
		goal = maxi(1, roundi(float(c.base) * (1.0 + float(c.get("grow", 0.0)) * depth())))
	var detail: String = _ores().pick_random() if kind.ends_with("_ore") else ""
	_push(j, {"kind": kind, "feat": false, "detail": detail, "goal": goal, "rain": randf() < float(cfg().rain_chance)})


## Nouvelle mission globale id : son but, sa récompense fixe (pépites : rain).
static func _add_feat(j: Journal, id: String) -> void:
	_push(j, {"kind": feat_kind(id), "fid": id, "feat": true, "detail": "", "goal": feat_goal(id), "rain": feat_reward(id).has("ore")})


## But d'une mission globale : le sien, ou le compte de ce qu'il faut tout trouver.
static func feat_goal(id: String) -> int:
	match feat_kind(id):
		"trials_all":  # toutes les épreuves que le jeu tire (pas celles de la console seulement)
			return Economy.drawn_trials().size()
		"all_ores":
			return TerminalOres.ids().size()
	return int(cfg().feats[id].get("goal", 1))


static func _push(j: Journal, m: Dictionary) -> void:
	m.merge({"id": j.next_id, "n": 0.0, "got": [], "pin": false})
	j.missions.append(m)
	j.next_id += 1


## Genre d'une mission globale : ce qu'elle compte (son id, pour celles qui n'en ont qu'un).
static func feat_kind(id: String) -> String:
	return cfg().feats[id].get("kind", id)


## Récompense fixe d'une mission globale : {"money"}, {"ore", "count"} ou les deux ; la sienne (reward, phase 3 : les prix
## y vont de 1 à 10 000) ou celle de sa difficulté.
static func feat_reward(id: String) -> Dictionary:
	var c: Dictionary = cfg().feats[id]
	return c.get("reward", cfg().feat_rewards[str(int(c.tier))])


## Trop de contrats : les plus anciens, ni épinglés ni finis, s'en vont.
static func _trim(j: Journal) -> void:
	var open := j.missions.filter(func(m): return not m.feat and not done(m) and not m.pin)
	var extra := j.missions.filter(func(m): return not m.feat).size() - int(cfg().open_max)
	for k in mini(extra, open.size()):
		j.missions.erase(open[k])


## Missions globales dont le prérequis est là, ni ouvertes ni déjà réclamées.
static func open_feats(j: Journal) -> void:
	for id in cfg().feats:
		if not j.feats.has(id) and not is_open(j, id) and feat_open(id):
			_add_feat(j, id)


static func is_open(j: Journal, id: String) -> bool:
	return j.missions.any(func(m): return m.feat and m.get("fid", m.kind) == id)


## Étage d'ouverture d'une mission globale : [phase, étage] (un nombre seul : phase 1). Dans une phase qui repart de zéro
## (restart), celles des phases passées se rouvrent au même étage, ou à « again » (étage) si elle prend toute la phase.
static func feat_from(id: String) -> Array:
	var c: Dictionary = cfg().feats[id]
	var f: Variant = c.get("from", int(Economy.base.phases["1"].floor_min))
	var at: Array = [int(f[0]), int(f[1])] if f is Array else [1, int(f)]
	if at[0] < GameState.phase and Economy.data.get("reset", false):
		return [GameState.phase, int(c.get("again", at[1]))]
	return at


## Phase qui repart de zéro (GameState._reset_progress) : contrats et missions globales en cours, finies ou non, s'en vont
## avec leur récompense (elle paierait les premiers étages) ; les globales sont à refaire, à leur étage (feat_from).
## Celles déjà réclamées le restent.
static func restart(j: Journal) -> void:
	j.missions.clear()
	j.claimed.clear()
	for key in j.found.keys():
		if str(key).begins_with("missions:"):  # sinon, plus aucun contrat aux étages déjà vus au passage d'avant
			j.found.erase(key)
	j.changed.emit()


static func reached(at: Array) -> bool:
	return GameState.phase > at[0] or (GameState.phase == at[0] and GameState.max_floor >= at[1])


## Prérequis d'une mission globale : une amélioration achetée (needs), son étage atteint (from).
static func feat_open(id: String) -> bool:
	if Edition.locked(id):  # infaisable dans cette édition
		return false
	var c: Dictionary = cfg().feats[id]
	if c.has("needs") and GameState.level(c.needs) <= 0:
		return false
	if c.get("group", false) and not grouped(GameState.journal):
		return false
	return reached(feat_from(id))


## Mission globale encore fermée qu'on laisse deviner (brouillée) : son étage est le prochain, ou elle n'attend plus
## que son outil.
static func teased(j: Journal, id: String) -> bool:
	if Edition.locked(id) or j.feats.has(id) or is_open(j, id) or (cfg().feats[id].get("group", false) and not grouped(j)):
		return false
	var at := feat_from(id)
	return reached(at) or (at[0] == GameState.phase and at[1] == GameState.max_floor + 1)


## Missions du groupe (feats « group ») : seulement pour qui a déjà joué à plusieurs, sans quoi elles resteraient là.
static func grouped(j: Journal) -> bool:
	return j.group.total("time") > 0.0


static func done(m: Dictionary) -> bool:
	return float(m.n) >= float(m.goal)


static func pinned() -> Array:
	return GameState.journal.missions.filter(func(m): return m.pin)


## Ce qui se passe en jeu (Journal.record) : what, son détail (minerai, épreuve…), sa quantité.
static func progress(j: Journal, what: String, detail: String, n: float) -> bool:
	var moved := false
	for m in j.missions:
		if done(m):
			continue
		var before := float(m.n)
		match m.kind:
			"break", "sell", "store", "earn", "clear", "spin", "roombot", "scoop", "buy", "claim", "jackpot", "trick", "full", "ride", "short",\
				"group_trial", "gold", "podium":
				if what == m.kind:  # compteur du même nom
					m.n = before + n
			"break_ore", "sell_ore", "store_ore":
				if what == m.kind.trim_suffix("_ore") and detail == m.detail:
					m.n = before + n
			"trial":
				if what == "trial":
					m.n = before + 1
			"boss":
				if what == "boss":
					m.n = before + 1
			"boss_fast":
				if what == "boss" and n >= float(cfg().boss_fast):
					m.n = 1
			"trials_all", "props":
				if what == ("trial" if m.kind == "trials_all" else "prop") and not detail in m.got:
					m.got.append(detail)
					m.n = m.got.size()
			"all_ores":
				if not Economy.data.get("reset", false):
					if what == "found":
						m.n = TerminalOres.tally()[0]
				elif what == "ore" and not detail in m.got:  # tout est déjà au Registre : ce qu'on retrouve depuis
					m.got.append(detail)
					m.n = m.got.size()
		if float(m.n) != before:
			m.n = minf(float(m.n), float(m.goal))
			moved = true
	return moved


## Prix du prochain étage à débloquer depuis le plus haut atteint (sur un boss, le dernier prix en dessous).
static func next_price() -> float:
	var f := GameState.max_floor
	var price := Economy.elevator_price(f)
	while price <= 0.0 and f > int(Economy.data.floor_min):
		f -= 1
		price = Economy.elevator_price(f)
	return price


## Récompense de m maintenant : {"money": argent, "ore": minerai des pépites, "count": pépites}.
static func reward(m: Dictionary) -> Dictionary:
	if m.feat:
		var r := feat_reward(m.get("fid", m.kind))
		return {"money": float(r.get("money", 0)), "ore": r.get("ore", ""), "count": int(r.get("count", 0))}
	var value := Economy.round_down(next_price() * float(cfg().share))
	if not m.rain:
		return {"money": value, "ore": "", "count": 0}
	var ore: String = Economy.materials_until(GameState.max_floor).back()
	var unit := Economy.fragment_value(ore, GameState.max_floor)
	var count := mini(int(value / unit), int(cfg().rain_max))
	return {"money": Economy.round_down(value - count * unit), "ore": ore, "count": count}


## Raison pour laquelle la pluie ne peut pas tomber ici et maintenant ; vide si elle peut.
static func blocked(w: MineFloor, m: Dictionary) -> String:
	if not m.rain:
		return ""
	if is_instance_valid(w.trials.current):
		return "CLAIM_NOT_TRIAL"
	if Economy.is_boss(w.level_floor) and not GameState.boss_beaten(w.level_floor):
		return "CLAIM_NOT_BOSS"
	return ""


## Réclame m : argent crédité, pluie lancée, fait d'armes noté (contrat : gardé dans Journal.claimed).
static func claim(w: MineFloor, m: Dictionary) -> void:
	if not done(m) or not blocked(w, m).is_empty():
		return
	var r := reward(m)
	var j := GameState.journal
	j.missions.erase(m)
	if m.feat:
		j.feats[m.get("fid", m.kind)] = true
	else:  # gardé pour être revu en bas de la liste, avec ce qu'il a rapporté
		m.pin = false
		m["paid"] = r
		j.claimed.append(m)
	j.record("claim")
	Telemetry.note("mission", {"id": m.get("fid", m.kind), "feat": m.feat, "goal": m.goal, "money": r.money, "ore": r.ore, "n": r.count})
	GameState.money += r.money
	if r.count > 0 and is_instance_valid(w.dispenser):
		w.dispenser.expel(r.ore, r.count)
	open_feats(j)
	GameState.save_game()
	j.changed.emit()
