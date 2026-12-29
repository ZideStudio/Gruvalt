class_name FloorMissions
extends RefCounted
## Missions d'étage (Missions) : à chaque nouvel étage de mine atteint, cinq missions, une par famille (balance.json,
## missions.families : mine, vente, outil, adresse) plus une libre, et la prime de qui les finit toutes. Celles de l'étage
## d'avant s'en vont, sauf les finies, encore à réclamer à leur montant.
## Buts (missions.goals) : la part « goal » de ce qu'un joueur moyen fait à cet étage (FloorPay.work), jamais plus de
## « goal_max » ; sous « least », ou sans l'outil « needs », la mission n'est pas tirée. of : ce qu'elle suit, s'il n'a pas son
## nom ; share : sa part ; time : essai chronométré (MissionPace), la part « share » du mieux que ses outils permettent. Rien qui
## dépende de la chance ni d'une épreuve : aucune mission ne doit pouvoir bloquer.

const PRIME := "floor_all"  # genre de la prime : « Termine les missions de l'étage »
const SKILL := "skill"  # famille d'adresse : jamais tirée deux fois, sauf s'il ne reste qu'elle
const BUY_PART := 0.5  # améliorations demandées : leur prix, au plus cette part des ventes de l'étage


## Fait du carnet (Journal.found) : l'étage a tiré ses missions.
static func key() -> String:
	return "missions:" + _here()


static func _here() -> String:
	return Journal.floor_key(GameState.phase, Missions.home_floor())


## Missions de l'étage finies, et leur nombre ; zéro s'il n'en a pas.
static func tally() -> Vector2i:
	var j := GameState.journal
	for list in [j.missions, j.claimed]:
		for m in list:
			if m.kind == PRIME and m.at == _here():
				return Vector2i(int(m.n), int(m.goal))
	return Vector2i.ZERO


static func draw(j: Journal) -> void:
	j.found[key()] = true
	var last := []  # celles de l'étage d'avant, à varier
	for m in j.missions + j.claimed:
		if not m.feat:
			last.append(m.kind)
			if m.kind == PRIME and not Missions.done(m):
				_note(m)
	j.missions = j.missions.filter(func(m): return m.feat or Missions.done(m))
	j.claimed.clear()
	var f := Missions.home_floor()
	var pool := _pool(f)
	var kinds := _pick(pool, last)
	var prime := float(Missions.cfg().prime)
	var total := FloorPay.missions(f)
	for kind in kinds:
		_push(j, kind, pool[kind][0], pool[kind][1], total * (1.0 - prime) / kinds.size(), randf() < float(Missions.cfg().rain_chance))
	_push(j, PRIME, kinds.size(), "", total * prime, true)


static func _push(j: Journal, kind: String, goal: int, detail: String, value: float, rain: bool) -> void:
	Missions.push(j, {"kind": kind, "feat": false, "at": _here(), "detail": detail, "goal": goal, "pay": Missions.purse(value, rain)})


## Avancée de m quand what se produit n fois ; la prime, elle, n'avance qu'avec les autres (finished).
static func count(m: Dictionary, what: String, detail: String, n: float) -> float:
	var kind: String = m.kind
	if kind in MissionPace.KINDS:  # le meilleur essai
		return maxf(float(m.n), n) if what == kind else float(m.n)
	var mine: bool = what == kind.trim_suffix("_ore") and (not kind.ends_with("_ore") or detail == m.detail)
	return float(m.n) + (n if mine else 0.0)


## Mission d'étage finie : la prime avance ; elle-même finie, l'étage est bouclé (série « floors » de Feats).
static func finished(j: Journal, m: Dictionary) -> void:
	if m.kind == PRIME:
		_note(m)
		j.record("floors")
		return
	for p in j.missions:
		if p.kind == PRIME and p.at == m.at and not Missions.done(p):
			p.n = float(p.n) + 1.0
			if Missions.done(p):
				finished(j, p)


## Logs d'analyse : missions finies à cet étage, une fois toutes finies ou l'étage quitté pour le suivant.
static func _note(m: Dictionary) -> void:
	Telemetry.note("floor_missions", {"at": m.at, "n": int(m.n), "of": int(m.goal)})


## Missions qui ont un sens à l'étage f : genre -> [but, minerai].
static func _pool(f: int) -> Dictionary:
	var out := {}
	var ores := _ores(f)
	for kind in Missions.cfg().goals:
		var c: Dictionary = Missions.cfg().goals[kind]
		if c.has("needs") and GameState.level(c.needs) <= 0:
			continue
		var ore: String = ores.keys().pick_random() if kind.ends_with("_ore") else ""
		var goal := goal_of(f, kind, ores.get(ore, 1.0))
		if goal > 0 and (kind != "buy" or _buyable(goal, f)):
			out[kind] = [goal, ore]
	return out


## But de la mission kind à l'étage f (part : celle de son minerai) ; 0 si elle n'y a pas de sens.
static func goal_of(f: int, kind: String, part := 1.0) -> int:
	var c: Dictionary = Missions.cfg().goals[kind]
	var usual := FloorPay.work(f, c.get("of", kind)) * float(c.get("share", 1.0)) * part
	var goal := _round(usual, INF) if c.has("time") \
		else _round(minf(usual * float(Missions.cfg().goal), float(c.get("most", INF))), usual * float(Missions.cfg().goal_max))
	return goal if goal >= int(c.get("least", 1)) else 0


## Compte rond, au plus most : à l'unité sous 20, puis deux chiffres (140, 350, 2 500).
static func _round(v: float, most: float) -> int:
	var step := 1.0
	if v >= 20.0:
		var ten := pow(10.0, floorf(log(v) / log(10.0)))
		step = ten / 10.0 if v / ten < 2.0 else ten / 2.0
	var out := roundf(v / step) * step
	return int(out if out <= most else floorf(minf(v, most) / step) * step)


## Minerais assez présents à l'étage f pour en demander, et leur part de ses blocs ; la pierre à défaut d'autre.
static func _ores(f: int) -> Dictionary:
	var table: Dictionary = Economy.floor_spec(f).ores
	var total := 0.0
	for m in table:
		total += float(table[m])
	var out := {}
	for m in table:
		if m != "stone" and float(table[m]) / total >= float(Missions.cfg().ore_min):
			out[m] = float(table[m]) / total
	return out if not out.is_empty() else {"stone": float(table.get("stone", total)) / total}


## Assez d'améliorations à portée pour en demander n : les moins chères tiennent dans les ventes de l'étage.
static func _buyable(n: int, f: int) -> bool:
	var costs := []
	for tab in TerminalUpgrades.ROWS:
		if not GameState.available(tab):
			continue
		var ids: Array = TerminalUpgrades.ROWS[tab]
		if tab in ids and GameState.level(tab) <= 0:  # l'outil d'abord : ses améliorations sont encore brouillées
			ids = [tab]
		for id in ids:
			if GameState.available(id) and not TerminalTabs.later(id):
				for lvl in range(GameState.level(id), mini(GameState.cap(id), GameState.level(id) + n)):
					costs.append(Economy.upgrade_cost(id, lvl))
	costs.sort()
	return costs.size() >= n and costs.slice(0, n).reduce(func(a, b): return a + b, 0.0) <= FloorPay.work(f, "earn") * BUY_PART


## Une mission par famille, puis la libre (et celles des familles qui n'ont rien ici) parmi les autres.
static func _pick(pool: Dictionary, last: Array) -> Array:
	var out := []
	var free := []
	for family in Missions.cfg().families:
		var kinds: Array = Missions.cfg().families[family]
		_take(out, kinds, pool, last)
		if family != SKILL:
			free.append_array(kinds)
	while out.size() < int(Missions.cfg().floor):
		if not _take(out, free, pool, last) and not _take(out, Missions.cfg().families[SKILL], pool, last):
			break
	return out


## Ajoute à out un genre de kinds au hasard : de préférence ni à l'étage d'avant, ni proche d'un autre (casser, casser du fer).
static func _take(out: Array, kinds: Array, pool: Dictionary, last: Array) -> bool:
	var left := kinds.filter(func(k): return pool.has(k) and not k in out)
	var bases := out.map(func(k): return k.trim_suffix("_ore"))
	var fresh := left.filter(func(k): return not k in last and not k.trim_suffix("_ore") in bases)
	if left.is_empty():
		return false
	out.append((fresh if not fresh.is_empty() else left).pick_random())
	return true
