class_name NetPeople
extends RefCounted
## Ce qu'on sait des membres du groupe (Net) : étage, phase, état, n° de prisonnier et argent lus dans leurs données de
## membre (entiers stricts et bornés, sinon absents), mot de leur phase à côté du pseudo (Novice, Vétéran, Légende), et
## leur ordre d'avancée.

## Données de membre, bornées : étage, phase, état (Wire.View), n° de prisonnier ; pour la salle de monitoring
## (ControlPeople) : plus haut étage atteint, prestige, prestige supplémentaire (absents : version d'avant).
const INFO := {"f": Vector2i(-99, 0), "p": Vector2i(1, 9), "s": Vector2i(0, 9), "n": Vector2i(1, 99999),
	"u": Vector2i(-99, 0), "g": Vector2i(0, 99), "x": Vector2i(0, 99999)}
const MONEY_DIGITS := 15  ## argent (`m`) : au-delà des entiers 32 bits des autres, lu à part
const BLOCKS_DIGITS := 12  ## blocs cassés de sa partie (`k`, GroupWatch), lu à part aussi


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
	var k: String = Net.link.member_data(id, "k")
	if not k.is_empty() and k.length() <= BLOCKS_DIGITS and k.is_valid_int() and k[0].is_valid_int():
		out["k"] = k.to_int()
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


## Étage et phase d'un ami qui joue (sa présence Steam `gv`, « étage:phase », bornés comme INFO) ; vide sinon.
static func friend(id: int) -> Dictionary:
	if not Net.online():
		return {}
	var parts: PackedStringArray = Net.link.presence(id, "gv").split(":")
	if parts.size() != 2:
		return {}
	var out := {}
	for k in 2:
		var s := parts[k]
		var lim: Vector2i = INFO["f" if k == 0 else "p"]
		if s.is_empty() or s.length() > 4 or not s.is_valid_int() or not (s[0] == "-" or s[0].is_valid_int()):
			return {}
		var v := s.to_int()
		if v < lim.x or v > lim.y:
			return {}
		out["f" if k == 0 else "p"] = v
	return out


## « Vétéran · Étage -7 », sous un pseudo (menu) : titre de l'Ascension et étage.
static func status(i: Dictionary) -> String:
	if not i.has("p") or not i.has("f"):
		return ""
	return "%s · %s" % [Net.tr("PHASE_%d" % clampi(i.p, 1, Economy.PHASES)), Net.tr("FLOOR_N") % i.f]
