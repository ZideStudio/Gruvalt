class_name Missions
extends RefCounted
## Missions (onglet du terminal, débloqué au -8 de la phase 1 ; réglages : balance.json « missions »), rangées dans le
## carnet (Journal.missions). Deux familles :
## - missions d'étage (FloorMissions) : cinq et la prime de qui les finit toutes, tirées à chaque nouvel étage de mine
##   atteint. Ce sont celles du plus haut (home_floor) : redescendre, remonter ou affronter un boss n'y change rien. Elles
##   paient ensemble autant que les ventes de l'étage : sans elles, il dure deux fois plus longtemps ;
## - missions globales (Feats) : séries à paliers et exploits, ouverts peu à peu et gardés d'une phase à l'autre.
## Progression : Journal.record (ce qui se passe en jeu). Récompense (pay : {"money", "ore", "count"}) figée au tirage, ou
## une fois finie pour une globale : rien à gagner à attendre. Pépites : expulsées par la zone de livraison (Dispenser).

const RAIN_REST := 0.1  # reste d'une récompense en pépites donné en argent : à partir de cette part, sinon oublié
const RAIN_LEAST := 5  # pépites d'une récompense : d'un minerai assez commun pour qu'il en tombe au moins autant


static func cfg() -> Dictionary:
	return Economy.base.missions


## Étage dont on a les missions : le plus haut étage de mine atteint (ni un boss, ni le 0 : ils n'en tirent pas).
static func home_floor() -> int:
	var f := mini(GameState.max_floor, int(Economy.data.last_floor))
	while f > int(Economy.data.floor_min) and Economy.is_boss(f):
		f -= 1
	return f


## Arrivée sur un étage (MineFloor), ou achat d'un outil : missions du nouvel étage de mine atteint, globales qui s'ouvrent.
static func arrive() -> void:
	if not GameState.available("missions"):
		return
	var j := GameState.journal
	if not j.has(FloorMissions.key()):
		FloorMissions.draw(j)
	Feats.open(j)
	j.changed.emit()


## Phase qui repart de zéro (GameState._reset_progress) : les missions d'étage s'en vont ; les globales gardent leur
## compteur et leurs paliers (Feats.restart).
static func restart(j: Journal) -> void:
	j.missions = j.missions.filter(func(m): return m.feat)
	j.claimed.clear()
	for key in j.found.keys():
		if str(key).begins_with("missions:"):  # sinon, plus aucun tirage aux étages déjà vus au passage d'avant
			j.found.erase(key)
	Feats.restart(j)
	j.changed.emit()


static func push(j: Journal, m: Dictionary) -> void:
	m.merge({"id": j.next_id, "n": 0.0, "pin": false})
	j.missions.append(m)
	j.next_id += 1


static func done(m: Dictionary) -> bool:
	return float(m.n) >= float(m.goal)


static func pinned() -> Array:
	return GameState.journal.missions.filter(func(m): return m.pin)


## Ce qui se passe en jeu (Journal.record) : what, son détail (minerai, épreuve…), sa quantité. Vrai si une mission a bougé.
static func progress(j: Journal, what: String, detail: String, n: float) -> bool:
	var moved := false
	var over := []  # finies à l'instant : traitées une fois toutes à jour (finir l'une peut en faire avancer une autre)
	for m in j.missions:
		if done(m):
			continue
		var now := Feats.count(j, m, what, n) if m.feat else FloorMissions.count(m, what, detail, n)
		now = minf(now, float(m.goal))
		if now != float(m.n):
			m.n = now
			moved = true
			if done(m):
				over.append(m)
	for m in over:
		if m.feat:
			Feats.freeze(m)
		else:
			FloorMissions.finished(j, m)
	return moved


## Récompense de m : {"money": argent, "ore": minerai des pépites, "count": pépites}.
static func reward(m: Dictionary) -> Dictionary:
	return m.pay if m.has("pay") else Feats.pay(m)


## Récompense de value : en argent, ou (rain) en pépites du minerai le plus rare croisé dont il en tombe au moins
## RAIN_LEAST ; au-delà de rain_max, le reste en argent.
static func purse(value: float, rain: bool) -> Dictionary:
	if rain:
		var ores := Economy.materials_until(home_floor())
		ores.reverse()
		for ore in ores:
			var unit := Economy.fragment_value(ore, home_floor())
			var n := mini(roundi(value / unit), int(cfg().rain_max))
			if n >= RAIN_LEAST:
				var rest := value - n * unit
				return {"money": FloorPay.round_pay(rest) if rest > value * RAIN_REST else 0.0, "ore": ore, "count": n}
	return {"money": FloorPay.round_pay(value), "ore": "", "count": 0}


## Récompense relue d'une sauvegarde (JSON : les nombres reviennent en flottants).
static func read_pay(d: Dictionary) -> Dictionary:
	var ore := str(d.get("ore", ""))
	return {"money": float(d.get("money", 0.0)), "ore": ore, "count": int(d.get("count", 0)) if Economy.base.materials.has(ore) else 0}


## Raison pour laquelle la récompense ne peut pas être donnée ici et maintenant (pluie de pépites, bonus) ; vide sinon.
static func blocked(w: MineFloor, m: Dictionary) -> String:
	var gift := Feats.bonus(m)
	if int(reward(m).count) == 0 and gift.is_empty():
		return ""
	if is_instance_valid(w.trials.current):
		return "CLAIM_NOT_TRIAL"
	if Economy.is_boss(w.level_floor) and not GameState.boss_beaten(w.level_floor):
		return "CLAIM_NOT_BOSS"
	if not gift.is_empty():
		return w.bonuses.refused(gift)
	return ""


## Réclame m : argent crédité, pépites et bonus lancés ; mission d'étage gardée (Journal.claimed) pour être revue.
static func claim(w: MineFloor, m: Dictionary) -> void:
	if not done(m) or not blocked(w, m).is_empty():
		return
	var r := reward(m)
	var gift := Feats.bonus(m)
	var j := GameState.journal
	j.missions.erase(m)
	if m.feat:
		j.feats.erase(m.fid)  # ordre de réclamation : la dernière tout en bas de la liste
		j.feats[m.fid] = int(m.step) + 1
	else:
		m.pin = false
		j.claimed.append(m)
	j.record("claim")
	Telemetry.note("mission", {"id": m.fid if m.feat else m.kind, "feat": m.feat, "step": m.get("step", 0), "goal": m.goal,
		"money": r.money, "ore": r.ore, "n": r.count, "bonus": gift})
	GameState.money += r.money
	if int(r.count) > 0 and is_instance_valid(w.dispenser):
		w.dispenser.expel(r.ore, int(r.count))
	if not gift.is_empty():
		w.bonuses.start(gift, float(cfg().bonus_time))
	Feats.open(j)
	GameState.save_game()
	j.changed.emit()
