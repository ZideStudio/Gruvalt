class_name Needs
extends RefCounted
## Besoins vitaux du prisonnier (phase 2 et au-delà), données pures : nutrition (food), hydratation (drink), vigilance
## (sleep), vessie (bladder), transit (bowel). Chacun compte le temps de jeu écoulé depuis son dernier soulagement
## (GameState.needs, en secondes) ; sa jauge (0 à 1) monte entre `start` et `max` (data/balance.json, bloc `needs`).
## Un besoin s'éveille en atteignant son étage dans la phase 2 (`floor`), tous dès la phase 3.

const IDS := ["food", "drink", "sleep", "bladder", "bowel"]
const WAIT := "nap_wait"  # clé de GameState.needs : attente avant le prochain dodo (s)


static func spec(id: String) -> Dictionary:
	return Economy.data.needs[id]


## Ce besoin existe-t-il déjà pour ce joueur ?
static func unlocked(id: String) -> bool:
	if GameState.phase < 2:
		return false
	return GameState.phase > 2 or GameState.max_floor >= int(spec(id).floor)


static func elapsed(id: String) -> float:
	return float(GameState.needs.get(id, 0.0))


## Jauge de 0 (rien) à 1 (au pire).
static func level(id: String) -> float:
	var s := spec(id)
	return clampf((elapsed(id) - float(s.start)) / (float(s.max) - float(s.start)), 0.0, 1.0)


static func is_critical(id: String) -> bool:
	return unlocked(id) and level(id) >= float(Economy.data.needs.critical)


## Fait passer le temps de jeu ; rend les besoins qui viennent de devenir critiques.
static func advance(delta: float) -> Array[String]:
	var crossed: Array[String] = []
	for id in IDS:
		if not unlocked(id):
			continue
		var before := is_critical(id)
		GameState.needs[id] = elapsed(id) + delta
		if not before and is_critical(id):
			crossed.append(id)
	if float(GameState.needs.get(WAIT, 0.0)) > 0.0:
		GameState.needs[WAIT] = maxf(float(GameState.needs[WAIT]) - delta, 0.0)
	return crossed


## Force la jauge à k (0 à 1) : console, tutoriel.
static func set_level(id: String, k: float) -> void:
	var s := spec(id)
	GameState.needs[id] = float(s.start) + clampf(k, 0.0, 1.0) * (float(s.max) - float(s.start))


## Soulage le besoin d'une part de sa jauge (1 : en entier, le délai de grâce repart de zéro).
static func relieve(id: String, share := 1.0) -> void:
	var s := spec(id)
	var left := maxf(level(id) - share, 0.0)
	GameState.needs[id] = 0.0 if left <= 0.0 else float(s.start) + left * (float(s.max) - float(s.start))
	if id == "sleep":
		GameState.needs[WAIT] = float(Economy.data.needs.nap_gap)


## Dodo permis : le besoin est éveillé et l'attente d'après le dernier est finie.
static func nap_ready() -> bool:
	return unlocked("sleep") and float(GameState.needs.get(WAIT, 0.0)) <= 0.0


## Durée aléatoire (s) de la pause aux toilettes : la plus longue des besoins à soulager.
static func sit_time(rng: RandomNumberGenerator, ids: Array) -> float:
	var t := 0.0
	for id in ids:
		var r: Array = spec(id).sit
		t = maxf(t, rng.randf_range(float(r[0]), float(r[1])))
	return t
