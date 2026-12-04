#!/usr/bin/env python3
"""Simulation d'équilibrage de Gruvalt (data/balance.json).

Un joueur moyen joue étage par étage : il casse, transporte et vend ; il achète les déblocages dès qu'ils sont là, les
améliorations qui se remboursent vite et ce qui ne coûte presque rien, puis l'ascenseur. Les pépites demandées par un
achat partent au stockage au lieu d'être vendues. Rapport : temps estimé par étage, achats faits, achats bloqués faute
d'un minerai sur l'étage.

Modèle volontairement simple : les chiffres du joueur (PLAYER) sont à recaler d'après les tests.

    python3 tools/balance_sim.py                   # rapport avec les prix actuels
    python3 tools/balance_sim.py --solve           # prix d'ascenseur qui tiennent les durées visées (TARGETS)
    python3 tools/balance_sim.py --solve --write   # et les écrit dans balance.json
    python3 tools/balance_sim.py --buys            # détail des achats, étage par étage
    python3 tools/balance_sim.py --states          # écrit data/dev_states.json (console : floor auto)
    python3 tools/balance_sim.py --missions        # but de chaque mission globale / ce que le joueur fait d'ici la fin de phase
"""
import argparse
import copy
import json
import math
import re
from pathlib import Path

BALANCE = Path(__file__).resolve().parent.parent / "data" / "balance.json"
STATES = BALANCE.parent / "dev_states.json"

# Durée visée par étage de mine (minutes), par phase ; les boss durent leur combat.
TARGETS = {1: {-13: 5, -12: 7, -11: 10}, 2: {}}
TARGET_DEFAULT = {1: 15, 2: 20}

# Joueur moyen, pas optimal (secondes, mètres).
PLAYER = {
	"walk": 4.5,  # m/s en moyenne, virages compris (Player.SPEED : 5)
	"efficiency": 0.7,  # part du temps vraiment utile : hésitations, terminal, détours
	"block": 0.6,  # par bloc : viser, se placer
	"pick": 0.45,  # ramasser une pépite à la main
	"throw_reach": 4.0,  # lancer à la main dans le collecteur, de cette distance
	"throw": 0.6,  # lancer ce qu'on tient
	"scoop": 0.12,  # seau : par pépite (un coup en ramasse plusieurs)
	"drop": 1.5,  # largage d'une dalle, en plus de slab_delay
	"ride": 20,  # ascenseur entre deux étages
	"intro": 60,  # nouvelle partie : montée du -14, bienvenue, tutoriel lu
	"surface": 120,  # le 0, puis la chute au fond de la phase suivante
	"event_every": 400,  # un événement toutes les ~400 s sur les étages qui en ont (events.chances)
	"boss_gap": 25,  # entre deux faces d'un boss : remontée du bloc, événement
	"horizon": 300,  # un achat doit se rembourser avant la fin de l'étage, plus ce délai
	"cheap": 0.08,  # et tout ce qui coûte moins que cette part du prix de l'étage s'achète
	"contracts_done": 0.6,  # part des contrats d'un étage menés à bien (Missions), payés à l'étage suivant
	"feats_done": 0.7,  # part des missions globales ouvertes à un étage, finies et payées à l'étage suivant
}
## Par épreuve (Events.KINDS) : durée moyenne, alerte, préparation et résultat compris (s), part gagnée.
EVENTS = {
	"moves": (32, 0.85), "colors": (22, 0.8), "fill": (47, 0.75), "pressure": (16, 0.75), "targets": (37, 0.65),
	"dino": (37, 0.6), "rain": (40, 0.55), "freeze": (55, 0.6), "anomaly": (40, 0.6), "echo": (85, 0.6), "lasers": (50, 0.6), "flight": (45, 0.6), "gas": (55, 0.6), "stealth": (100, 0.55), "flood": (60, 0.55),
}
NUGGETS = 7  # pépites par bloc (Blocks : 5 à 9)
ROOM_SCALE, MOUTH = 3.0, 1.3  # MineFloor.ROOM_SCALE, profondeur du collecteur (Collector.D)
TABS = {"bucket": "bucket", "bucket_size": "bucket", "vacuum": "vacuum", "suction": "vacuum", "range": "vacuum",
	"send": "vacuum", "throw_range": "vacuum", "backpack": "backpack", "backpack_size": "backpack",
	"collector_size": "collector", "collector_power": "collector", "slot": "slot", "slot_speed": "slot",
	"slot_bet": "slot", "slot_heat": "slot", "extractor": "extractor", "roombot": "roombot", "roombot_count": "roombot",
	"roombot_size": "roombot", "roombot_speed": "roombot", "roombot_brain": "roombot"}
NEEDS = {"grab_assist": "grab", "swing": "pick", "bucket_size": "bucket", "suction": "vacuum", "range": "vacuum",
	"send": "vacuum", "throw_range": "vacuum", "backpack": "vacuum", "backpack_size": "backpack",
	"slot_speed": "slot", "slot_bet": "slot", "slot_heat": "slot", "roombot_count": "roombot", "roombot_size": "roombot",
	"roombot_speed": "roombot", "roombot_brain": "roombot"}
# Roombots : part des pépites qui retombent hors des croix (le reste est au joueur), écart moyen entre deux pépites
# ramassées selon l'intelligence (m), arrêt au collecteur (s).
BOT_SHARE, BOT_GAP, BOT_DUMP = 0.6, [3.0, 2.2, 1.9, 1.6], 1.5


def roundi(x):  # roundi de GDScript : la moitié s'éloigne de zéro
	return int(math.floor(x + 0.5))


class Eco:
	"""Economy.gd en Python : vue de la phase, améliorations, étages."""

	def __init__(self, base):
		self.base = base
		self.set_phase(1)

	def set_phase(self, p):
		self.phase = p
		self.d = dict(self.base)
		if p > 1:
			self.d.update(self.base["phases"][str(p)])

	def spec(self, f):
		return self.d["floors"][str(f)]

	def cells(self, f, key):
		v = self.spec(f).get(key, [])
		n = self.spec(f)["grid"]
		return n * n if v == "all" else len(v)

	def up(self, i):
		return self.d["upgrades"][i]

	def value(self, i, lvl):
		return self.up(i)["base"] + self.up(i)["per"] * lvl

	def umax(self, i, p):
		top = self.up(i)["max"]
		for t in self.up(i).get("tiers", [])[: p - 1]:
			top = t["max"]
		return top

	def unlock_at(self, i):
		u = self.d["unlocks"].get(i, self.base["floor_min"])
		return (u[0], u[1]) if isinstance(u, list) else (1, u)

	def cap(self, i, p, top):
		most, u = self.umax(i, p), self.up(i)
		if "caps" not in u or p > self.unlock_at(i)[0]:
			return most
		return min(most, max([v for f, v in u["caps"].items() if top >= int(f)], default=0))

	def tier(self, i, lvl):
		u = self.up(i)
		out, top = (u, 0), u["max"]
		for t in u.get("tiers", []):
			if lvl < top:
				break
			out, top = (t, top), t["max"]
		return out

	def cost(self, i, lvl):
		t, start = self.tier(i, lvl)
		return math.floor(t["cost"] * t["growth"] ** (lvl - start) + 0.001)

	def frags(self, i, lvl):
		t, start = self.tier(i, lvl)
		g = t.get("fragment_growth", 1.0)
		return {m: roundi(n * g ** (lvl - start)) for m, n in t.get("fragments", {}).items()}

	def event_kinds(self, f):
		"""Economy.event_kinds : la liste de l'étage, sinon celle du boss d'en dessous, sinon event_kinds de la phase."""
		if "events" in self.spec(f):
			return self.spec(f)["events"]
		below = [int(b) for b in self.d["bosses"] if int(b) < f]
		return self.d["bosses"][str(max(below))].get("events", self.d["event_kinds"]) if below else self.d["event_kinds"]

	def price(self, f):
		return float(self.d["elevator_prices"].get(str(f), 0))

	def boss_time(self, f):
		b = self.d["bosses"][str(f)]
		return b["time"] + (4 * b.get("rounds", 1) - 1) * PLAYER["boss_gap"] + 30


class State:
	def __init__(self):
		self.money, self.tier, self.phase, self.top, self.idle = 0.0, 0, 1, -999, 0.0
		self.lv, self.store = {}, {}
		self.tally = {"earn": 0.0, "sell": 0.0, "mined": 0.0, "event": 0.0}  # pour --missions

	def l(self, i):
		return self.lv.get(i, 0)

	def clone(self):  # bien plus rapide que copy.deepcopy, appelé à chaque achat envisagé
		s = copy.copy(self)
		s.lv, s.store = dict(self.lv), dict(self.store)
		return s


def available(eco, st, tab):
	p, f = eco.unlock_at(tab)
	return st.phase > p or (st.phase == p and st.top >= f)


def can_upgrade(eco, st, i):
	if i in TABS and not available(eco, st, TABS[i]):
		return False
	return (i not in NEEDS or st.l(NEEDS[i]) > 0) and st.l(i) < eco.cap(i, st.phase, st.top)


def rates(eco, st, f):
	"""Revenu ($/s) et pépites par seconde de chaque minerai, sur l'étage f."""
	P, d, spec = PLAYER, eco.d, eco.spec(f)
	v = lambda i: eco.value(i, st.l(i))
	n = spec["grid"]
	blocks = n * n + eco.cells(f, "top") + eco.cells(f, "high")
	total = sum(spec["ores"].values())
	ores = {m: q / total for m, q in spec["ores"].items()}
	mats = d["materials"]
	hits = sum(q * max(1, mats[m]["hits"] - st.tier) for m, q in ores.items())
	worth = sum(q * mats[m]["value"] for m, q in ores.items())
	mine = hits * d["swing_cooldown"] / v("swing") + P["block"]
	# Distances : la grille au centre, le collecteur contre le mur ; sa puissance tire les pépites de plus loin.
	r = (n / 2.0 + 5.0) * ROOM_SCALE
	far = r - MOUTH
	reach = v("collector_power") * math.sqrt(5) * r
	mouth = v("collector_size")
	near_n, far_n = far - n / 2.0 - 1.0, far + n / 2.0 + 1.0
	auto = 1.0 if v("collector_power") >= 1.0 else min(1.0, max(0.0, (reach - near_n) / (far_n - near_n)))
	walk = lambda dist: 2.0 * max(0.0, dist - reach) / P["walk"]
	c = int(v("grab"))
	pick = P["pick"] * (1.0 - v("grab_assist"))
	best = (walk(far - P["throw_reach"] * mouth) + c * pick + P["throw"]) / c
	if st.l("bucket") > 0:
		c = int(v("bucket_size"))
		best = min(best, (walk(far - 1.5) + c * (P["scoop"] + 1.0 / d["bucket_pour"]) + 1.0) / c)
	if st.l("vacuum") > 0:
		c = d["vacuum_bag"] + (int(v("backpack_size")) if st.l("backpack") > 0 else 0)
		suck = min(40.0, v("range") * math.sqrt(v("suction")))
		top, ramp = v("send"), d["send_ramp"]
		first = top * (d["send_min_ratio"] + 1.0) / 2.0 * ramp  # pépites expulsées pendant la montée en cadence
		expel = ramp * c / first if c <= first else ramp + (c - first) / top
		shot = v("throw_range") * 1.3 * mouth
		best = min(best, (walk(far - shot) + c / suck + expel + 0.8) / c)
	slab = 0.0 if st.l("extractor") > 0 else d["slab_delay"] + P["drop"]
	bots = 0.0  # part des pépites que ramassent les Roombots, au plus BOT_SHARE
	if st.l("roombot") > 0:
		c, speed = v("roombot_size"), v("roombot_speed")
		trip = c * BOT_GAP[int(v("roombot_brain"))] / speed + 2.0 * far / speed + BOT_DUMP
		made = NUGGETS / mine  # pépites tirées par seconde de minage
		bots = min(BOT_SHARE, v("roombot_count") * c / trip / made)
	t = blocks * (mine + NUGGETS * best * (1.0 - auto) * (1.0 - bots)) + slab
	per_s = blocks * NUGGETS / t * P["efficiency"]
	return per_s * worth, {m: per_s * q for m, q in ores.items()}


def candidates(eco, st):
	out = []  # (genre, id, argent, pépites)
	for i in eco.d["upgrades"]:
		if can_upgrade(eco, st, i):
			out.append(("up", i, eco.cost(i, st.l(i)), eco.frags(i, st.l(i))))
	nxt = eco.d["pickaxes"][st.tier + 1] if st.tier + 1 < len(eco.d["pickaxes"]) else None
	if st.l("pick") > 0 and nxt:
		out.append(("forge", nxt["name"], nxt["cost_money"], nxt["cost_fragments"]))
	return out


def bought(st, c):
	s = st.clone()
	if c[0] == "forge":
		s.tier += 1
	else:
		s.lv[c[1]] = s.l(c[1]) + 1
	return s


def is_unlock(eco, c):
	"""Nouvel objet ou nouvel onglet : le joueur l'achète dès qu'il le peut."""
	return c[0] == "up" and (eco.up(c[1])["max"] == 1 or c[1] in ("grab", "extractor"))


def missing(st, frags, mr):
	"""Pépites qui manquent au stockage ; None si l'une n'existe pas sur l'étage."""
	need = {m: n - st.store.get(m, 0) for m, n in frags.items() if n > st.store.get(m, 0)}
	return None if any(mr.get(m, 0.0) <= 0.0 for m in need) else need


def choose(eco, st, f, price, inc, mr, blocked):
	worth = lambda m: eco.d["materials"][m]["value"]
	feas = []
	for c in candidates(eco, st):
		need = missing(st, c[3], mr)
		if need is None:
			blocked.add((c[1], ",".join(c[3])))
			continue
		feas.append((c, c[2] + sum(n * worth(m) for m, n in need.items())))
	if not feas:
		return None
	unl = [(c, k) for c, k in feas if is_unlock(eco, c) and st.l(c[1]) == 0]
	if unl:
		return min(unl, key=lambda x: x[1])[0]
	rest = max(0.0, price - st.money) + PLAYER["horizon"] * inc
	best, gain = None, 0.0
	for c, k in feas:
		inc2 = rates(eco, bought(st, c), f)[0]
		if inc2 > inc:
			g = rest * (1.0 / inc - 1.0 / inc2) - k / inc  # temps gagné, coût compris
			if g > gain:
				best, gain = c, g
	if best:
		return best
	cheap = [(c, k) for c, k in feas if k <= PLAYER["cheap"] * price]
	return min(cheap, key=lambda x: x[1])[0] if cheap else None


def wait(eco, st, f, money, frags, inc, mr):
	"""Attend d'avoir money et les pépites : temps passé (événements compris). Les pépites voulues vont au stockage."""
	worth = lambda m: eco.d["materials"][m]["value"]
	events, ev, every = eco.spec(f).get("event", 0) > 0, eco.d["events"], PLAYER["event_every"]
	kinds = eco.event_kinds(f) if events else []  # tirées au hasard selon leur poids : la moyenne pondérée de l'étage
	weight = {k: ev[k].get("weight", 1) for k in kinds}
	total_w = sum(weight.values()) or 1.0
	ev_time = sum(EVENTS[k][0] * weight[k] for k in kinds) / total_w
	ev_win = sum(EVENTS[k][1] * weight[k] for k in kinds) / total_w
	total = 0.0
	while total < 1e6:  # au-delà, l'étage est de toute façon hors cible
		need = missing(st, frags, mr) or {}
		kept = sum(n * worth(m) for m, n in need.items())
		t = max([max(0.0, money + kept - st.money) / inc] + [n / mr[m] for m, n in need.items()])
		if events and st.idle + t >= every:  # un événement tombe avant : on avance jusqu'à lui, puis on reprend
			dt = every - st.idle
			share = {m: min(n, mr[m] * dt) for m, n in need.items()}
			st.money += inc * dt - sum(q * worth(m) for m, q in share.items())
			for m, q in share.items():
				st.store[m] = st.store.get(m, 0) + q
			win = ev_win
			_count(st, inc * dt - sum(q * worth(m) for m, q in share.items()), mr, dt, win)
			st.money = st.money * (1 - (1 - win) * (1 - ev["lose_keep"])) + win * ev["reward_share"] * eco.price(f)
			st.idle = 0.0
			total += dt + ev_time
			continue
		st.money += inc * t - kept
		_count(st, inc * t - kept, mr, t, 0.0)
		for m, n in need.items():
			st.store[m] = st.store.get(m, 0) + n
		st.idle += t if events else 0.0
		return total + t
	return total


def play_floor(eco, st, f, price, log=None, blocked=None, limit=math.inf):
	"""Joue l'étage f jusqu'à prendre l'ascenseur au prix donné ; renvoie le temps passé (s), ou dès qu'il passe limit."""
	st.top = max(st.top, f)
	if eco.spec(f).get("boss"):
		return eco.boss_time(f) + PLAYER["ride"]
	eco.d["elevator_prices"][str(f)] = price  # le gain d'un événement en dépend (prix essayé par --solve)
	t, blocked = 0.0, blocked if blocked is not None else set()
	for _ in range(2000):
		inc, mr = rates(eco, st, f)
		c = choose(eco, st, f, price, inc, mr, blocked)
		if c is None:
			t += wait(eco, st, f, price, {}, inc, mr)
			st.money -= price
			return t + PLAYER["ride"]
		t += wait(eco, st, f, c[2], c[3], inc, mr)
		if t > limit:
			return t
		st.money -= c[2]
		for m, n in c[3].items():
			st.store[m] -= n
		st.__dict__.update(bought(st, c).__dict__)
		if log is not None:
			lvl = st.tier if c[0] == "forge" else st.l(c[1])
			log.append("%s %d" % (c[1], lvl) if c[0] == "up" else "pioche " + c[1])
	raise RuntimeError("étage %d : trop d'achats" % f)


def target(phase, f):
	return TARGETS[phase].get(f, TARGET_DEFAULT[phase]) * 60.0


def solve_price(eco, st, f, extra=0.0):
	"""Prix qui fait durer l'étage f son temps visé, extra (s) déjà compté (recherche par dichotomie, en échelle log)."""
	lo, hi, goal = 1.0, 1e10, target(st.phase, f) - extra
	for _ in range(18):  # 10 décades / 2^18 : à 0,01 % près
		mid = math.sqrt(lo * hi)
		if play_floor(eco, st.clone(), f, mid, limit=2 * goal) < goal:
			lo = mid
		else:
			hi = mid
	return nice(lo)


def nice(x):  # deux chiffres significatifs, arrondi vers le bas : le prix trouvé tient encore la durée
	step = 10 ** max(0, math.floor(math.log10(max(x, 1))) - 1)
	return int(math.floor(x / step) * step)


def missions_bonus(eco, st, phase, f):
	"""Récompenses des missions ouvertes à l'étage f (contrats, missions globales), versées en arrivant au suivant ;
	pépites comptées à leur valeur de vente."""
	m, at = eco.base["missions"], eco.base["unlocks"]["missions"]
	at = tuple(at) if isinstance(at, list) else (1, at)
	if (phase, f) < at:
		return 0.0
	price, g = eco.price(f), f
	while price <= 0 and g > eco.d["floor_min"]:  # boss : le dernier prix en dessous (Missions.next_price)
		g -= 1
		price = eco.price(g)
	out = PLAYER["contracts_done"] * m["per_floor"] * m["share"] * price
	for c in m["feats"].values():
		fr = c.get("from", eco.base["floor_min"])
		if (tuple(fr) if isinstance(fr, list) else (1, fr)) != (phase, f) or ("needs" in c and st.l(c["needs"]) <= 0):
			continue
		r = m["feat_rewards"][str(c["tier"])]
		out += PLAYER["feats_done"] * (r.get("money", 0) + r.get("count", 0) * eco.base["materials"].get(r.get("ore"), {"value": 0})["value"])
	return out


def snapshot(st):
	"""Partie du joueur moyen à son arrivée sur un étage, pour la console (floor auto)."""
	return {"money": max(0, int(st.money)), "pickaxe": st.tier, "upgrades": {k: v for k, v in sorted(st.lv.items()) if v > 0},
		"storage": {m: int(n) for m, n in sorted(st.store.items()) if int(n) > 0}}


def _count(st, sold, mr, t, won):
	"""Ce que fait le joueur pendant t (--missions) : argent des ventes, pépites vendues et tirées, épreuves gagnées."""
	worth = sum(mr.values()) or 1.0
	st.tally["earn"] += sold
	st.tally["mined"] += worth * t
	st.tally["sell"] += max(0.0, sold) / max(1e-9, st.tally.get("_value", 1.0))
	st.tally["event"] += won


# Mission globale (son genre) -> ce qui la fait avancer, par étage (--missions) ; les autres genres ne sont pas simulés.
NATURAL = {
	"earn": lambda d, eco, f: d["earn"],
	"sell": lambda d, eco, f: d["sell"],
	"break": lambda d, eco, f: d["mined"] / NUGGETS,
	"clear": lambda d, eco, f: d["mined"] / NUGGETS / max(1, eco.spec(f)["grid"] ** 2 + eco.cells(f, "top") + eco.cells(f, "high")),
	"event": lambda d, eco, f: d["event"],
	"boss": lambda d, eco, f: d["boss"],
	"buy": lambda d, eco, f: d["buy"],
	"claim": lambda d, eco, f: 0 if d["boss"] else PLAYER["contracts_done"] * eco.base["missions"]["per_floor"],
}


def missions_report(base, floors):
	"""Chaque mission globale : son but, ce que le joueur moyen fait de son étage d'ouverture à la fin de sa phase (sans
	farmer), le rapport des deux. Bandes visées par difficulté (tier) dans tools/CLAUDE.md."""
	eco = Eco(base)
	print("\nmission      tier  ouverte    but        naturel     but/naturel")
	for fid, c in base["missions"]["feats"].items():
		kind = c.get("kind", fid)
		fr = c.get("from", base["floor_min"])
		ph, f0 = (fr[0], fr[1]) if isinstance(fr, list) else (1, fr)
		eco.set_phase(ph)
		nat = sum(NATURAL[kind](d, eco, f) for (p, f), d in floors.items() if p == ph and f >= f0) if kind in NATURAL else None
		goal = c.get("goal", 1)
		print("%-12s %4d  P%d %4d  %10s  %10s  %s" % (fid, c["tier"], ph, f0, "{:,}".format(goal).replace(",", " "),
			"-" if nat is None else "{:,}".format(int(nat)).replace(",", " "), "-" if not nat else "%3.0f %%" % (100.0 * goal / nat)))


def run(base, solve=False, buys=False, states=None, floors=None):
	eco, st = Eco(base), State()
	prices, total = {}, 0.0
	print("étage  prix ascenseur  temps (visé)   revenu/min  argent  achats")
	for phase in range(1, 3):
		if phase > 1:
			if not eco.base.get("phases", {}).get(str(phase)):
				break
			total += PLAYER["surface"]
			st.phase, st.top, st.idle = phase, -999, 0.0
			eco.set_phase(phase)
		prices[phase], gift = {}, 0.0
		for f in range(eco.d["floor_min"], eco.d["last_floor"] + 1):
			bonus = missions_bonus(eco, st, phase, f - 1) if f > eco.d["floor_min"] else 0.0
			st.money += bonus
			gift += bonus
			if states is not None:
				states.setdefault(str(phase), {})[str(f)] = snapshot(st)
			boss = eco.spec(f).get("boss")
			intro = PLAYER["intro"] if f == eco.d["floor_min"] and phase == 1 else 0.0
			price = 0 if boss else (solve_price(eco, st, f, intro) if solve else eco.price(f))
			if not boss:
				prices[phase][str(f)] = price
			log, blocked = [], set()
			before = dict(st.tally)
			spec = eco.spec(f)
			total_q = sum(spec["ores"].values())
			st.tally["_value"] = sum(q / total_q * eco.d["materials"][m]["value"] for m, q in spec["ores"].items())
			t = play_floor(eco, st, f, price, log, blocked) + intro
			if floors is not None:
				floors[(phase, f)] = {k: st.tally[k] - before.get(k, 0.0) for k in ("earn", "sell", "mined", "event")}
				floors[(phase, f)]["boss"] = 1 if boss else 0
				floors[(phase, f)]["buy"] = len(log)
			total += t
			inc = rates(eco, st, f)[0] * 60 if not boss else 0
			goal = "boss" if boss else "%5.1f" % (target(phase, f) / 60)
			if not boss and t > target(phase, f) * 1.1:
				goal += " TROP LONG : achats trop chers pour cet étage"
			print("P%d %3d  %12s  %5.1f (%s)  %10s  %6d  %s" % (phase, f, "-" if boss else "{:,}".format(int(price)).replace(",", " "),
				t / 60, goal, "{:,}".format(int(inc)).replace(",", " "), st.money, ", ".join(log) if buys else len(log)))
			if blocked and buys:
				print("         bloqués faute de minerai : " + ", ".join(sorted("%s (%s)" % b for b in blocked)))
		if states is not None:
			states[str(phase)]["0"] = snapshot(st)
		print("Phase %d : %.0f min au total (missions : %s versés)" % (phase, total / 60, "{:,}".format(int(gift)).replace(",", " ")))
	print("Niveaux finaux : " + ", ".join("%s %d" % (k, v) for k, v in sorted(st.lv.items())) + ", pioche %d" % st.tier)
	return prices


def write(prices):
	"""Remplace les lignes elevator_prices de balance.json (phase 1 à la racine, puis phases.<n>), sans toucher au reste."""
	text = BALANCE.read_text()
	lines = [k for k, line in enumerate(text.split("\n")) if '"elevator_prices"' in line]
	rows = text.split("\n")
	for k, phase in zip(lines, sorted(prices)):
		body = ", ".join('"%s": %d' % (f, p) for f, p in prices[phase].items())
		rows[k] = re.sub(r'\{.*\}', "{ " + body + " }", rows[k])
	BALANCE.write_text("\n".join(rows))


if __name__ == "__main__":
	ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
	ap.add_argument("--solve", action="store_true", help="cherche les prix d'ascenseur des durées visées")
	ap.add_argument("--write", action="store_true", help="avec --solve : écrit les prix dans balance.json")
	ap.add_argument("--buys", action="store_true", help="détail des achats par étage")
	ap.add_argument("--states", action="store_true", help="écrit la partie du joueur moyen à chaque étage (floor auto)")
	ap.add_argument("--missions", action="store_true", help="but des missions globales / ce que fait le joueur moyen")
	a = ap.parse_args()
	states = {} if a.states else None
	floors = {} if a.missions else None
	found = run(json.loads(BALANCE.read_text()), a.solve, a.buys, states, floors)
	if floors is not None:
		missions_report(json.loads(BALANCE.read_text()), floors)
	if a.solve and a.write:
		write(found)
		print("Prix écrits dans " + str(BALANCE))
	if states is not None:
		body = ",\n".join('\t"%s": {\n%s\n\t}' % (p, ",\n".join('\t\t"%s": %s' % (f, json.dumps(s)) for f, s in fl.items()))
			for p, fl in states.items())
		STATES.write_text("{\n" + body + "\n}\n")
		print("Parties écrites dans " + str(STATES))
