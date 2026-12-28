class_name ControlPeople
extends RefCounted
## Prisonniers suivis au grand écran de la salle de monitoring (ControlScreen) : nous, en direct (l'étage défile avec
## la cabine) ; en groupe, les vrais autres membres (NetPeople.info : ce qu'ils ne publient pas reste inconnu) ; seul,
## ceux des salles voisines (GameState.rivals) et quelques autres, inventés une fois pour toute la partie d'après notre
## n° de prisonnier, qui changent d'étage de temps en temps.

const OTHERS := 7  # prisonniers montrés en plus de nous, seul
const MOVE := 45.0  # ils changent d'étage au plus toutes les tant de secondes
const UNKNOWN := 1  # étage inconnu : aucun n'est au-dessus de 0
const FORTUNE := [400000.0, 800000.0, 8500000.0]  # la plus grosse fortune inventée, par phase (data/CLAUDE.md)


## [{name, phase, prestige, extra, money, floor, max, me}], du plus avancé au moins avancé.
static func rows(w: MineFloor) -> Array:
	var out := [_me(w)]
	if Net.social():
		for id in Net.members():
			if id != Net.me():
				out.append(_member(id))
	else:
		out.append_array(_invented())
	for k in out.size():
		out[k].merge({"rank": out[k].phase * 100000 + (out[k].prestige + out[k].extra) * 1000 + (out[k].max if out[k].max <= 0 else -99)})
	out.sort_custom(func(a, b): return a.rank > b.rank if a.rank != b.rank else str(a.name) < str(b.name))
	return out


static func _me(w: MineFloor) -> Dictionary:
	var f := GameState.floor_num
	var e := w.elevator
	if e.riding or absf(e.cabin.position.y - Shaft.floor_y(f)) > 1.0:  # trajet ou chute : l'étage sous la cabine
		f = Shaft.floor_at(e.cabin.position.y - Elevator.SPACING * 0.35)
	var name := Net.my_name()
	if name.is_empty() or name == "?":
		name = _number(GameState.prisoner)
	return {"name": name + "  " + w.tr("NET_YOU"), "phase": GameState.phase, "prestige": GameState.prestige,
		"extra": GameState.prestige_extra, "money": floorf(GameState.money), "floor": f, "max": GameState.max_floor, "me": true}


static func _member(id: int) -> Dictionary:
	var i := NetPeople.info(id)
	var name := Net.name_of(id)
	if name == "?" and i.has("n"):
		name = _number(i.n)
	return {"name": name, "phase": int(i.get("p", 0)), "prestige": int(i.get("g", 0)), "extra": int(i.get("x", 0)),
		"money": float(i.get("m", -1)), "floor": int(i.get("f", UNKNOWN)), "max": int(i.get("u", UNKNOWN)), "me": false}


static func _invented() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(GameState.prisoner)
	var names: Array = Economy.data.rivals.names.filter(func(n): return not GameState.rivals.any(func(r): return r.name == n))
	var out := []
	for k in OTHERS:
		var p: int = [3, 1, 2, 1, 2, 3, 1][k % 7]
		var low := int(Economy.base.phases[str(p)].floor_min)
		var top := rng.randi_range(low + 1, -1)
		var money := roundf(exp(lerpf(log(100.0), log(FORTUNE[p - 1]), rng.randf())))
		var number := rng.randi_range(1000, 99999)
		var phase_shift := rng.randf()
		var prestige := rng.randi_range(0, 4) if p == 3 else 0
		var name := _number(number)
		if k < GameState.rivals.size():
			name = str(GameState.rivals[k].name)
			money = float(GameState.rivals[k].money)
		elif k - GameState.rivals.size() < names.size():
			name = str(names[k - GameState.rivals.size()])
		var slot := floori(Time.get_ticks_msec() / 1000.0 / MOVE + phase_shift)
		var at := top - absi(hash(Vector2i(number, slot))) % mini(4, top - low + 1)
		out.append({"name": name, "phase": p, "prestige": prestige, "extra": 0, "money": money, "floor": at, "max": top, "me": false})
	return out


static func _number(n: int) -> String:
	return "#%05d" % n
