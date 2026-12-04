class_name NetPeople
extends RefCounted
## Ce qu'on sait des membres du groupe (Net) : étage, phase, état, n° de prisonnier et argent lus dans leurs données de
## membre (entiers stricts et bornés, sinon absents), mot de leur phase à côté du pseudo (Novice, Vétéran, Légende), et
## leur ordre d'avancée.

## Données de membre, bornées : étage, phase, état (Wire.View), n° de prisonnier.
const INFO := {"f": Vector2i(-99, 0), "p": Vector2i(1, 9), "s": Vector2i(0, 9), "n": Vector2i(1, 99999)}
const MONEY_DIGITS := 15  ## argent (`m`) : au-delà des entiers 32 bits des autres, lu à part


static func info(id: int) -> Dictionary:
	var out := {}
	if not Net.in_group():
		return out
	for k in INFO:
		var s: String = Net.link.member_data(id, k)
		if s.length() <= 6 and (s.is_valid_int() and (s[0] == "-" or s[0].is_valid_int())):
			var v := s.to_int()
			if v >= INFO[k].x and v <= INFO[k].y:
				out[k] = v
	var m: String = Net.link.member_data(id, "m")
	if not m.is_empty() and m.length() <= MONEY_DIGITS and m.is_valid_int() and m[0].is_valid_int():
		out["m"] = m.to_int()
	return out


## Dernière épreuve de id (TrialSync) : instant de l'horloge du groupe où son attente est partie de zéro ; 0 s'il ne
## peut pas en avoir, ou si la donnée est mal formée. La nôtre : celle que nous publions.
static func trial_mark(id: int) -> int:
	if not Net.in_group():
		return 0
	var s: String = Net.trial_mark if id == Net.me() else Net.link.member_data(id, "e")
	return s.to_int() if s.length() <= 10 and s.is_valid_int() and s[0].is_valid_int() and s[0] != "0" else 0


## Membres (en sourdine exclus) qui peuvent avoir une épreuve commune : [leur nombre, l'instant de la plus ancienne
## dernière épreuve parmi eux] ; [0, 0] si personne.
static func trial_pool() -> Array:
	var count := 0
	var oldest := 0
	for id in Net.members():
		var m := trial_mark(id)
		if m > 0 and not Net.guard.muted(id):
			count += 1
			oldest = m if oldest == 0 else mini(oldest, m)
	return [count, oldest]


## Mot de la phase p, à côté d'un pseudo : Novice, Vétéran, Légende. Rien n'y trahit le retour au fond après le 0.
static func rank(p: int) -> String:
	return Net.tr("PHASE_%d" % clampi(p, 1, 3))


## Membres du plus avancé au moins avancé : phase, puis étage (plus près du 0), à égalité l'ordre des places.
static func ranking() -> Array[int]:
	var out: Array[int] = Net.seats.duplicate()
	var key := {}
	for id in out:
		var i := info(id)
		key[id] = int(i.get("p", 1)) * 1000 + int(i.get("f", -99))
	out.sort_custom(func(a: int, b: int) -> bool:
		return key[a] > key[b] if key[a] != key[b] else Net.seats.find(a) < Net.seats.find(b))
	return out


## « -7  Vétéran », pour une ligne de la liste, du menu ou du chat.
static func where(id: int) -> String:
	var i := info(id)
	var bits := PackedStringArray()
	if i.has("f"):
		bits.append(str(i.f))
	if i.has("p"):
		bits.append(rank(i.p))
	return "  ".join(bits)
