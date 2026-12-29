class_name Feats
extends RefCounted
## Missions globales (Missions), balance.json « missions.feats » : id -> ses paliers, steps : [phase, étage d'ouverture, but
## (0 : tout ce qu'il y a à trouver), récompense (part de celle des missions de l'étage), bonus de salle offert avec elle,
## facultatif]. Deux sortes :
## - séries (kind : ce qu'elles comptent) : « Mineur II », leur compteur court sur toute la partie (Journal.totals), la
##   jauge ne repart jamais de zéro ;
## - exploits (sans kind) : un nom et un défi, d'adresse, de chance ou de découverte.
## needs : outil à posséder ; group : seulement pour qui a déjà joué à plusieurs. Un palier à la fois : le suivant s'ouvre une
## fois le précédent réclamé (Journal.feats : paliers réclamés) et son étage atteint. Montant selon l'étage, figé une fois finie.

const NOTHING := 0  # next_at : rien à montrer
const TOOL := 1  # next_at : elle n'attend plus que son outil
const SIGNALS := {"trials_all": "won", "all_ores": "ore", "bonuses": "found"}  # ce qui les fait avancer, s'il n'a pas leur nom


static func cfg(id: String) -> Dictionary:
	return Missions.cfg().feats[id]


static func has(id: String) -> bool:
	return Missions.cfg().feats.has(id)


static func steps(id: String) -> Array:
	return cfg(id).steps


## Ce que compte une mission globale : son genre, ou elle-même (exploits).
static func kind(id: String) -> String:
	return cfg(id).get("kind", id)


static func series(id: String) -> bool:
	return cfg(id).has("kind")


static func goal(id: String, k: int) -> int:
	match kind(id):
		"trials_all":  # toutes les épreuves que le jeu tire (pas celles de la console seulement)
			return Economy.drawn_trials().size()
		"all_ores":
			return TerminalOres.ids().size()
	return int(steps(id)[k][2])


## Paliers déjà réclamés.
static func claimed(j: Journal, id: String) -> int:
	return int(j.feats.get(id, 0))


static func is_open(j: Journal, id: String) -> bool:
	return j.missions.any(func(m): return m.feat and m.fid == id)


## Ouvre les paliers dont c'est le moment.
static func open(j: Journal) -> void:
	for id in Missions.cfg().feats:
		var k := claimed(j, id)
		if k < steps(id).size() and not is_open(j, id) and _allowed(j, id) and _tooled(id) and _reached(id, k):
			var m := entry(id, k)
			Missions.push(j, m)
			m.n = minf(value(j, m.kind), float(m.goal))  # après push, qui part de zéro
			if Missions.done(m):
				freeze(m)


static func entry(id: String, k: int) -> Dictionary:
	return {"kind": kind(id), "feat": true, "fid": id, "step": k, "detail": "", "goal": goal(id, k)}


## Faisable dans cette édition, et avec d'autres joueurs si elle en demande.
static func _allowed(j: Journal, id: String) -> bool:
	return not Edition.locked(id) and (not cfg(id).get("group", false) or j.group.total("time") > 0.0)


static func _tooled(id: String) -> bool:
	return not cfg(id).has("needs") or GameState.level(cfg(id).needs) > 0


static func _reached(id: String, k: int) -> bool:
	var s: Array = steps(id)[k]
	return GameState.phase > int(s[0]) or (GameState.phase == int(s[0]) and GameState.max_floor >= int(s[1]))


## Étage d'ouverture du prochain palier, brouillé dans la liste ; TOOL : ouvert dès l'outil acheté ; NOTHING. Une mission déjà
## commencée l'annonce dès qu'il est dans cette phase, les autres seulement à l'étage d'avant.
static func next_at(j: Journal, id: String) -> int:
	var k := claimed(j, id)
	if k >= steps(id).size() or is_open(j, id) or not _allowed(j, id):
		return NOTHING
	var s: Array = steps(id)[k]
	if _reached(id, k):
		return TOOL
	return int(s[1]) if int(s[0]) == GameState.phase and (k > 0 or int(s[1]) == GameState.max_floor + 1) else NOTHING


## Dernier palier réclamé de id, pour sa ligne estompée.
static func last(j: Journal, id: String) -> Dictionary:
	var m := entry(id, clampi(claimed(j, id) - 1, 0, steps(id).size() - 1))
	m["n"] = m.goal
	return m


## Où en est ce que compte une mission, sur toute la partie ; les essais chronométrés partent de l'ouverture.
static func value(j: Journal, what: String) -> float:
	match what:
		"trials_all":
			return Economy.drawn_trials().filter(func(k): return j.has("won:" + k)).size()
		"all_ores":  # retrouvées depuis le début de la phase (Journal.find) : la 3 repart de zéro, le Registre non
			return TerminalOres.ids().filter(func(id): return j.has("now:ore:" + id)).size()
		"bonuses":
			return Bonuses.IDS.filter(func(id): return j.has("bonus:" + id)).size()
		"streak":
			return j.streak
		"rush", "burst":
			return 0.0
	return float(j.totals.get(what, 0.0))


## Faits « now:ore: » (Journal.find) de qui arrive à l'étage f de la phase en cours : ancienne sauvegarde, `floor auto`.
static func ores_before(f: int) -> Array:
	var out := {}
	for g in range(int(Economy.data.floor_min), f):
		for m in Economy.floor_spec(g).ores:
			out["now:ore:" + m] = true
		if Economy.is_boss(g):
			out["now:ore:red"] = true
			if Economy.data.get("single_red", false):
				out["now:ore:golden"] = true
	return out.keys()


## Avancée de m quand what se produit (n : sa quantité, ou le compte de l'essai en cours).
static func count(j: Journal, m: Dictionary, what: String, n: float) -> float:
	if what != SIGNALS.get(m.kind, m.kind):
		return float(m.n)
	match m.kind:
		"rush", "burst":  # le meilleur essai
			return maxf(float(m.n), n)
		"streak":  # retombe à zéro à la première ratée
			return n
	return maxf(float(m.n), value(j, m.kind))


static func pay(m: Dictionary) -> Dictionary:
	return Missions.purse(FloorPay.missions(Missions.home_floor()) * float(steps(m.fid)[int(m.step)][3]), true)


## Mission globale finie : son montant ne bouge plus.
static func freeze(m: Dictionary) -> void:
	m["pay"] = pay(m)


## Bonus de salle offert avec la récompense ; "" : aucun, ou pas encore découvert (il faut avoir cassé un bloc bonus).
static func bonus(m: Dictionary) -> String:
	if not m.feat:
		return ""
	var s: Array = steps(m.fid)[int(m.step)]
	return s[4] if s.size() > 4 and GameState.journal.has(Bonuses.FIRST) and Bonuses.unlocked(s[4]) else ""


## Phase qui repart de zéro : une globale dont l'outil est à racheter se referme, une finie est rechiffrée au nouvel étage.
static func restart(j: Journal) -> void:
	for key in j.found.keys():
		if str(key).begins_with("now:"):
			j.found.erase(key)
	j.missions = j.missions.filter(func(m): return Missions.done(m) or _tooled(m.fid))
	for m in j.missions:
		if Missions.done(m):
			freeze(m)


## Mission globale relue d'une sauvegarde : but et compteur d'aujourd'hui (balance.json a pu changer) ; vide si elle n'existe
## plus, ou plus à ce palier.
static func reread(j: Journal, m: Dictionary) -> Dictionary:
	var id := str(m.get("fid", ""))
	var k := int(m.get("step", 0))
	if not has(id) or k != claimed(j, id) or k >= steps(id).size():
		return {}
	var out := entry(id, k)
	out.merge({"id": int(m.id), "pin": bool(m.get("pin", false))})
	out["n"] = minf(maxf(float(m.get("n", 0.0)), value(j, out.kind)), float(out.goal))
	if Missions.done(out):
		out["pay"] = Missions.read_pay(m.pay) if m.get("pay") is Dictionary else pay(out)
	return out
