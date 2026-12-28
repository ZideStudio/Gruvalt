#!/usr/bin/env python3
"""Simulation d'équilibrage de Gruvalt (data/balance.json).

Un joueur moyen joue étage par étage : il casse, transporte et vend ; il achète les déblocages dès qu'ils sont là, les
améliorations qui se remboursent vite et ce qui ne coûte presque rien, puis l'ascenseur. Les pépites demandées par un
achat partent au stockage au lieu d'être vendues ; celles qui sont rares à son étage, il redescend les chercher là où
elles abondent, si l'aller-retour en ascenseur vaut le coup (redescentes). Rapport : temps estimé par étage, achats
faits, redescentes, achats bloqués faute d'un minerai dans la mine de la phase.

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

# Durée visée par étage de mine (minutes), par phase ; les boss durent leur combat. Phases visées : 1 h à 1 h 30,
# 2 h à 3 h, 7 h à 8 h (la 3 de 8 min par étage au début à ~18 en haut).
TARGETS = {1: {-13: 4, -12: 4, -11: 5}, 2: {},
	3: {-33: 8, -32: 8, -31: 9, -29: 10, -28: 11, -27: 12, -26: 13, -24: 14, -23: 15, -22: 15, -21: 16}}
TARGET_DEFAULT = {1: 6.5, 2: 5.5, 3: 17.5}

# Joueur moyen, pas optimal (secondes, mètres).
PLAYER = {
	"walk": 4.5,  # m/s en moyenne, virages compris (Player.SPEED : 5)
	"efficiency": 0.7,  # part du temps vraiment utile : hésitations, terminal, détours
	"block": 0.6,  # par bloc : viser, se placer
	"pick": 0.45,  # ramasser une pépite à la main
	"throw_reach": 4.0,  # lancer à la main dans le collecteur, de cette distance
	"throw": 0.6,  # lancer ce qu'on tient
	"scoop_aim": 0.2,  # seau : viser le prochain coup d'écope, en plus de bucket_scoop
	"pile": 3.0,  # pépites par m² autour du point visé : un coup d'écope en prend au plus pile × π × bucket_reach²
	"suck": 0.5,  # aspiration : pépites par seconde pour 1 m de portée et 1 m/s de force (VacuumGun.suck : le cône
	# couvre ~portée², chaque pépite y met portée / force à venir)
	"suck_cap": 200,  # et au plus, quel que soit l'aspirateur
	"drop": 1.5,  # largage d'une dalle, en plus de slab_delay
	"doors": 8,  # ascenseur : portes, carillon, avalage des pépites, en plus du trajet (Elevator)
	"intro": 60,  # nouvelle partie : montée du -14, bienvenue, tutoriel lu
	"surface": 120,  # le 0, puis la chute au fond de la phase suivante
	"trial_every": 400,  # une épreuve toutes les ~400 s sur les étages qui en ont (trials.chances)
	"boss_gap": 25,  # entre deux faces d'un boss : remontée du bloc, épreuve
	"boss_spin": 6,  # tourbillon des blocs rouges (décompte arrêté), remontée et retour du bloc
	"horizon": 600,  # un achat doit se rembourser avant la fin de l'étage, plus ce délai
	"stock": 3,  # redescente : pépites rapportées, en nombre d'achats pareils à celui qui les demande
	"ar": 4.0,  # lunettes RA et modules (rien à gagner, mais voulus) : achetés dès qu'ils coûtent moins que ces minutes de revenu
	"cheap_idle": 0.1,  # ce qui ne rapporte rien (machine à sous, seau quand l'aspirateur fait mieux) : bien moins
	"bundle": 1,  # et de quoi faire une fois les autres achats qui coûtent au plus ces minutes de revenu, tant qu'à descendre
	"forge": 240,  # une pioche est forgée dès qu'elle coûte au plus ce temps de revenu (s), pépites comprises
	"local": 120,  # au-delà de ce temps de minage ici (s), des pépites demandées valent une redescente
	"cheap": 0.5,  # et tout ce qui coûte moins que ces minutes de revenu s'achète (pas une part du prix de l'étage :
	# la durée trouvée par --solve sauterait d'un coup, une rafale d'achats devenus « pas chers »)
	"contracts_done": 0.6,  # part des contrats d'un étage menés à bien (Missions), payés à l'étage suivant
	"feats_done": 0.7,  # part des missions globales ouvertes à un étage, finies et payées à l'étage suivant
	"market_margin": 1.05,  # Bourse : il ne redescend vendre plus bas que si ça rapporte au moins ça de plus qu'ici
	"market_stay": 2,  # cycles de Bourse passés en bas par redescente : l'aller-retour s'y répartit
	"auto_block": 0.7,  # frappe continue : part du temps de visée et de placement par bloc qui reste
	"splash_side": 2.0,  # amplitude : voisins (côtés) encore là en moyenne, frappés à la chance de l'amélioration
	"splash_corner": 1.6,  # et diagonales (phase 3)
	"column_rest": 0.6,  # percée : part de la colonne encore debout au coup qui la brise (hauteur moyenne - 1)
	"layer_rest": 0.35,  # séisme : part des cases de la grille qui ont un bloc à la hauteur du coup
	"shake": 0.5,  # seau : part du versement où il est secoué (débit plein de bucket_pour, sinon mi-chemin du niveau d'avant)
}
## Par épreuve (Trials.KINDS) : durée moyenne, alerte, préparation et résultat compris (s), part gagnée.
TRIALS = {
	"moves": (32, 0.85), "colors": (22, 0.8), "fill": (47, 0.75), "pressure": (36, 0.65), "targets": (37, 0.65),
	"dino": (37, 0.6), "rain": (40, 0.55), "freeze": (55, 0.6), "anomaly": (40, 0.6), "echo": (85, 0.6), "lasers": (50, 0.6), "flight": (45, 0.6), "gas": (55, 0.6), "stealth": (100, 0.55), "flood": (60, 0.55), "sort": (65, 0.55), "cube": (130, 0.5),
}
NUGGETS = 7  # pépites par bloc, par défaut (Blocks : block_loot de la phase, voir nuggets())
SPACING = 16.0  # Shaft.PACE : durée d'un étage à la vitesse 1 (s)
ROOM_SCALE, MOUTH = 3.0, 1.3  # MineFloor.ROOM_SCALE, profondeur du collecteur (Collector.D)
TABS = {"bucket": "bucket", "bucket_size": "bucket", "bucket_grab": "bucket", "bucket_reach": "bucket", "bucket_pour": "bucket", "vacuum": "vacuum", "suction": "vacuum", "range": "vacuum",
	"send": "vacuum", "throw_range": "vacuum", "backpack": "backpack", "backpack_size": "backpack",
	"slot": "slot", "slot_speed": "slot",
	"slot_bet": "slot", "slot_heat": "slot", "elevator_speed": "elevator", "elevator_down": "elevator",
	"elevator_up": "elevator", "roombot": "roombot", "roombot_count": "roombot", "pick_auto": "pick_auto",
	"splash": "splash", "fuse": "fuse", "pick_column": "pick_column", "pick_layer": "pick_layer",
	"roombot_size": "roombot", "roombot_speed": "roombot", "roombot_brain": "roombot",
	"ar_glasses": "ar_glasses", "ar_alerts": "ar_glasses", "ar_missions": "ar_glasses", "ar_market": "ar_glasses", "ar_needs": "ar_glasses", "ar_boss": "ar_glasses"}
NEEDS = {"ar_alerts": "ar_glasses", "ar_missions": "ar_glasses", "ar_market": "ar_glasses", "ar_needs": "ar_glasses", "ar_boss": "ar_glasses", "fuse": "vacuum", "bucket_grab": "bucket", "bucket_reach": "bucket", "bucket_pour": "bucket", "bucket_size": "bucket", "suction": "vacuum", "range": "vacuum",
	"send": "vacuum", "throw_range": "vacuum", "backpack": "vacuum", "backpack_size": "backpack",
	"slot_speed": "slot", "slot_bet": "slot", "slot_heat": "slot", "roombot_count": "roombot", "roombot_size": "roombot",
	"roombot_speed": "roombot", "roombot_brain": "roombot"}
# Roombots : part des pépites qui retombent hors des croix (le reste est au joueur), écart moyen entre deux pépites
# ramassées selon l'intelligence (m), arrêt au collecteur (s).
BOT_SHARE, BOT_GAP, BOT_DUMP = 0.6, [3.0, 2.2, 1.9, 1.6], 1.5


def nuggets(eco):
	"""Pépites par bloc en moyenne : milieu de block_loot de la phase."""
	lo, hi = eco.d.get("block_loot", [NUGGETS, NUGGETS])
	return (lo + hi) / 2.0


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
		self.d.update(self.base["phases"][str(p)])  # chaque phase, la 1 comprise, dans phases.<n>
		self.d["floor_min0"] = self.base["phases"]["1"]["floor_min"]

	def spec(self, f):
		return self.d["floors"][str(f)]

	def heights(self, f):
		"""Economy.heights : blocs de chaque case (carte « heights », un chiffre par case ; sans carte, 1 partout)."""
		n, rows = self.spec(f)["grid"], self.spec(f).get("heights", [])
		return [int(rows[i // n][i % n]) if i // n < len(rows) else 1 for i in range(n * n)]

	def blocks(self, f):
		return sum(self.heights(f))

	def up(self, i, pick=0):
		"""Réglages d'une amélioration ; per_pickaxe (cadence) : complétés par ceux de la pioche pick (Economy._with_pickaxe)."""
		u = self.d["upgrades"][i]
		if u.get("per_pickaxe"):
			u = dict(u, **self.d["pickaxes"][pick].get(i, {}))
		return u

	def value(self, i, lvl, pick=0):
		u = self.up(i, pick)
		if "steps" in u:  # Economy.upgrade_value : valeurs posées niveau par niveau
			return u["steps"][max(0, min(lvl, len(u["steps"]) - 1))]
		return u["base"] + u["per"] * lvl

	def umax(self, i, p):
		top = self.up(i)["max"]
		for t in self.up(i).get("tiers", [])[: p - 1]:
			top = t["max"]
		return top

	def unlock_at(self, i):
		u = self.d["unlocks"].get(i, self.d["floor_min0"])
		return (u[0], u[1]) if isinstance(u, list) else (1, u)

	def cap(self, i, p, top):
		"""Economy.upgrade_cap : plafond de la phase, retenu par ses caps (étage atteint -> niveau maximal)."""
		most, ph = self.umax(i, p), self.base["phases"][str(p)]
		caps = ph.get("caps", {}).get(i, {})
		if not caps:
			return most
		start = 0 if p == 1 or ph.get("reset") else self.umax(i, p - 1)
		return min(most, max([start] + [v for f, v in caps.items() if top >= int(f)]))

	def tier(self, i, lvl, pick=0):
		u = self.up(i, pick)
		out, top = (u, 0), u["max"]
		for t in u.get("tiers", []):
			if lvl < top:
				break
			out, top = (t, top), t["max"]
		return out

	def cost(self, i, lvl, pick=0):
		t, start = self.tier(i, lvl, pick)
		return math.floor(t["cost"] * t["growth"] ** (lvl - start) + 0.001)

	def frags(self, i, lvl, pick=0):
		t, start = self.tier(i, lvl, pick)
		g = t.get("fragment_growth", 1.0)
		return {m: roundi(n * g ** (lvl - start)) for m, n in t.get("fragments", {}).items()}

	def trial_kinds(self, f):
		"""Economy.trial_kinds : la liste de l'étage, sinon celle du boss d'en dessous, sinon trial_kinds de la phase."""
		if "trials" in self.spec(f):
			return self.spec(f)["trials"]
		below = [int(b) for b in self.d["bosses"] if int(b) < f]
		return self.d["bosses"][str(max(below))].get("trials", self.d["trial_kinds"]) if below else self.d["trial_kinds"]

	def price(self, f):
		return float(self.d["elevator_prices"].get(str(f), 0))

	def boss_time(self, f):
		"""Décompte entier, plus les pauses : entre deux faces, ou à chaque frénésie ses épreuves à la suite."""
		b = self.d["bosses"][str(f)]
		if not b.get("frenzy"):
			return b["time"] + (4 * b.get("rounds", 1) - 1) * PLAYER["boss_gap"] + 30
		kinds = b.get("trials", self.d["trial_kinds"])
		weight = [self.d["trials"][k].get("weight", 1) for k in kinds]
		trial = sum(TRIALS[k][0] * w for k, w in zip(kinds, weight)) / sum(weight)
		return b["time"] + b.get("rounds", 1) * (b["frenzy"] * trial + PLAYER["boss_spin"]) + 30


class State:
	def __init__(self):
		self.money, self.tier, self.phase, self.top, self.idle, self.trips, self.trips_phase = 0.0, 0, 1, -999, 0.0, 0, 0
		self.lv, self.store = {}, {}
		self.x, self.mk, self.mtrips = {}, 1.0, 0  # Bourse : cotes, facteur de revenu de l'étage, redescentes pour vendre
		self.tally = {"earn": 0.0, "sell": 0.0, "mined": 0.0, "trial": 0.0}  # pour --missions

	def l(self, i):
		return self.lv.get(i, 0)

	def clone(self):  # bien plus rapide que copy.deepcopy, appelé à chaque achat envisagé
		s = copy.copy(self)
		s.lv, s.store, s.tally, s.x = dict(self.lv), dict(self.store), dict(self.tally), dict(self.x)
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
	v = lambda i: eco.value(i, st.l(i), st.tier)
	n = spec["grid"]
	blocks = eco.blocks(f)
	total = sum(spec["ores"].values())
	ores = {m: q / total for m, q in spec["ores"].items()}
	mats = d["materials"]
	hits = sum(q * max(1, mats[m]["hits"] - st.tier) for m, q in ores.items())
	worth = sum(q * mats[m]["value"] for m, q in ores.items()) * st.mk  # cours de la Bourse : market()
	sp = v("splash") if "splash" in d["upgrades"] else 0.0  # chaque coup frappe aussi des voisins (BlockSplash)
	spread = 1.0 + min(sp, 1.0) * P["splash_side"] + min(max(sp - 1.0, 0.0), 1.0) * P["splash_corner"]
	aim = P["block"] * (P["auto_block"] if st.l("pick_auto") > 0 else 1.0)
	col = v("pick_column") if "pick_column" in d["upgrades"] else 0.0  # percée : un coup brise parfois toute la colonne
	rest = P["column_rest"] * max(blocks / float(n * n) - 1.0, 0.0)
	lay = v("pick_layer") if "pick_layer" in d["upgrades"] else 0.0  # séisme : toute la couche
	mine = d["swing_cooldown"] / v("swing") / (spread / hits + col * (1.0 + rest) + lay * P["layer_rest"] * n * n) + aim
	NUG = nuggets(eco)
	# Distances : la grille au centre, le collecteur contre le mur ; salle de la phase 1 partout (MineFloor.ROOM_HALF), et
	# collecteur sans amélioration : il n'aspire que devant sa bouche, tout s'y porte.
	r = (3 / 2.0 + 5.0) * ROOM_SCALE
	far = r - MOUTH
	mouth, auto = 1.0, 0.0
	walk = lambda dist: 2.0 * max(0.0, dist) / P["walk"]
	c = int(v("grab"))
	pick = P["pick"] * (1.0 - v("grab_assist"))
	best = (walk(far - P["throw_reach"] * mouth) + c * pick + P["throw"]) / c
	if st.l("bucket") > 0:
		c = int(v("bucket_size"))
		per = max(1, min(int(v("bucket_grab")), int(P["pile"] * math.pi * v("bucket_reach") ** 2)))  # pépites par coup d'écope
		fill = math.ceil(c / per) * (d["bucket_scoop"] + P["scoop_aim"])
		lp = st.l("bucket_pour")
		low = (eco.value("bucket_pour", lp - 1, st.tier) + v("bucket_pour")) / 2.0 if lp > 0 else v("bucket_pour")
		pour = low + (v("bucket_pour") - low) * P["shake"]
		best = min(best, (walk(far - 1.5) + fill + c / pour + 1.0) / c)
	if st.l("vacuum") > 0:
		places = d["vacuum_bag"] + (int(v("backpack_size")) if st.l("backpack") > 0 else 0)
		k = max(1, int(v("fuse"))) if "fuse" in d["upgrades"] else 1  # fusion : k pépites par place, sorties en une
		c = places * k
		suck = min(P["suck_cap"], P["suck"] * v("range") * v("suction"))
		expel = send_time(d, v("send"), places)
		shot = v("throw_range") * 1.3 * mouth
		best = min(best, (walk(far - shot) + c / suck + expel + 0.8) / c)
	slab = d["slab_delay"] + P["drop"]
	bots = 0.0  # part des pépites que ramassent les Roombots, au plus BOT_SHARE
	if st.l("roombot") > 0:
		c, speed = v("roombot_size"), v("roombot_speed")
		trip = c * BOT_GAP[min(int(v("roombot_brain")), len(BOT_GAP) - 1)] / speed + 2.0 * far / speed + BOT_DUMP
		made = NUG / mine  # pépites tirées par seconde de minage
		bots = min(BOT_SHARE, v("roombot_count") * c / trip / made)
	t = blocks * (mine + NUG * best * (1.0 - auto) * (1.0 - bots)) + slab
	per_s = blocks * NUG / t * P["efficiency"]
	return per_s * worth, {m: per_s * q for m, q in ores.items()}


def send_time(d, top, shots):
	"""Player.send_gap : temps pour expulser shots pépites ; cadence de 1 / send_start à top, d'un même facteur par
	seconde, en send_ramp[0] + send_ramp[1] s par doublement."""
	low = min(1.0 / d["send_start"], top)
	ramp = d["send_ramp"][0] + d["send_ramp"][1] * math.log2(top / low)
	t = 0.0
	for _ in range(int(shots)):
		t += 1.0 / (low * (top / low) ** min(1.0, t / ramp))
	return t


def candidates(eco, st):
	out = []  # (genre, id, argent, pépites)
	for i in eco.d["upgrades"]:
		if can_upgrade(eco, st, i):
			out.append(("up", i, eco.cost(i, st.l(i), st.tier), eco.frags(i, st.l(i), st.tier)))
	nxt = eco.d["pickaxes"][st.tier + 1] if st.tier + 1 < len(eco.d["pickaxes"]) else None
	if nxt:
		out.append(("forge", nxt["name"], nxt["cost_money"], nxt["cost_fragments"]))
	return out


def bought(st, c):
	s = st.clone()
	if c[0] == "forge":
		s.tier += 1
		s.lv["swing"] = 0  # chaque pioche a sa propre cadence (TerminalTabs._forge)
	else:
		s.lv[c[1]] = s.l(c[1]) + 1
	return s


def is_unlock(eco, st, c):
	"""Nouvel objet, nouvel onglet, pioche suivante : le joueur l'achète dès qu'il le peut. L'ascenseur ne rapporte rien, il raccourcit
	les redescentes : nouvel onglet, il en prend la vitesse (2 niveaux) et la descente express, puis la montée express
	dès qu'il a dû redescendre une fois dans la phase."""
	if c[0] == "forge":  # nouvelle pioche : forgée dès qu'elle ne coûte plus que PLAYER["forge"] de revenu
		return True
	if c[1].startswith("ar_"):  # lunettes RA : ne rapportent rien, achetées quand elles ne coûtent que PLAYER["ar"] de revenu
		return False
	if c[1] == "elevator_speed":
		return st.l(c[1]) < 2
	if c[1] == "elevator_up":
		return st.trips > st.trips_phase
	return eco.up(c[1])["max"] == 1 or c[1] == "grab"


def market(eco, st, f):
	"""Bourse (Market) : facteur de revenu sur l'étage f, aux cours du moment, redescentes pour vendre comprises ; avance
	les cotes (st.x) d'autant de cycles que l'étage en dure (durée visée). À chaque cycle, le joueur vend ce qu'il mine
	ici, ou redescend un cycle sur l'étage qui rapporte le plus (aller-retour compté), s'il bat ici de market_margin."""
	c, mats = eco.base["market"], eco.d["materials"]
	if st.phase == 1 and f < eco.base["unlocks"]["market"]:
		return 1.0
	amp, cyc = c["amplitude"][min(st.phase, len(c["amplitude"])) - 1], c["cycle"]
	st.mk = 1.0
	low = [g for g in range(eco.d["floor_min"], f + 1) if not eco.spec(g).get("boss")]
	base = {}
	for g in low:
		mr = rates(eco, st, g)[1]
		base[g] = {m: r * mats[m]["value"] for m, r in mr.items()}  # argent par seconde, au prix de base
	reach = {m for g in low for m in base[g]}
	trip = {g: 2 * ride(eco, st, f, g) / PLAYER["market_stay"] for g in low}
	x = st.x
	earned = 0.0
	n = max(1, round(target(st.phase, f) / cyc))
	for _ in range(n):
		mult = lambda m: 1.0 + x.get(m, 0.0) * amp[0 if x.get(m, 0.0) < 0.0 else 1]
		inc = {g: sum(v * mult(m) for m, v in base[g].items()) for g in low}
		at, best = f, inc[f] * cyc
		for g in low:
			v = inc[g] * max(0.0, cyc - trip[g])
			if g != f and v > best * PLAYER["market_margin"] and v > (inc[at] * max(0.0, cyc - trip[at]) if at != f else 0.0):
				at = g
		got = inc[at] * max(0.0, cyc - trip[at]) if at != f else inc[f] * cyc
		earned += got
		st.mtrips += at != f
		paid = {m: v * mult(m) for m, v in base[at].items()}
		total = sum(paid.values())
		for m in set(x) | reach:
			part = paid.get(m, 0.0) / total
			v = x.get(m, 0.0) * (1.0 - c["recovery"]) - c["saturation"] * max(0.0, part - c["share"])
			if m in reach and m not in paid:
				v += c["demand"]
			x[m] = min(2.0, max(-1.0, v))
	return earned / (sum(base[f].values()) * cyc * n)


def mined(eco, m, f):
	"""Le minerai m sort d'un étage de la phase jusqu'à f (hors boss)."""
	return any(m in eco.spec(g)["ores"] and not eco.spec(g).get("boss") for g in range(eco.d["floor_min"], f + 1))


def missing(eco, st, f, frags):
	"""Pépites qui manquent au stockage ; None si l'une ne sort d'aucun étage de la phase jusqu'à f."""
	need = {m: n - st.store.get(m, 0) for m, n in frags.items() if n > st.store.get(m, 0)}
	return None if any(not mined(eco, m, f) for m in need) else need


def ride(eco, st, a, b):
	"""Trajet en ascenseur de l'étage a à b (s) : portes, puis la distance à la vitesse de la cabine ; au-delà de
	express_after étages, express_floors étages seulement si l'express du sens est acheté (ElevatorExpress)."""
	n = abs(b - a)
	speed = eco.value("elevator_speed", st.l("elevator_speed"))
	el = eco.base["elevator"]
	lv = st.l("elevator_down" if b < a else "elevator_up")
	if n > el["express_after"] and lv > 0:
		n = el["express_floors"][min(lv, len(el["express_floors"])) - 1]
	return PLAYER["doors"] + n * SPACING / speed


def source(eco, st, f, m, n, mr, inc):
	"""Étage où chercher n pépites de m : f, ou un étage en dessous si l'aller-retour, le minage là-bas et l'argent
	qu'on y gagne en moins coûtent moins de temps qu'à f."""
	best = (f, n / mr[m]) if mr.get(m, 0.0) > 0.0 else (None, math.inf)
	for g in range(eco.d["floor_min"], f):
		if eco.spec(g).get("boss") or m not in eco.spec(g)["ores"]:
			continue
		inc_g, mr_g = rates(eco, st, g)
		tg = n / mr_g[m]
		cost = 2 * ride(eco, st, f, g) + tg + max(0.0, inc - inc_g) * tg / inc
		if cost < best[1]:
			best = (g, cost)
	return best[0]


def fetch(eco, st, f, frags, inc, mr, stock):
	"""Redescentes : les pépites demandées qui abondent plus bas y sont minées, de quoi tenir stock achats pareils (le
	reste attend au stockage), et, tant qu'à descendre, celles des autres achats proches (au plus PLAYER["bundle"] min
	de revenu, une fois chacun) ; un trajet par étage visité, le plus profond d'abord. Temps passé."""
	worth = lambda m: eco.d["materials"][m]["value"]
	need = {m: n * stock for m, n in (missing(eco, st, f, frags) or {}).items()}
	if need:
		for c in candidates(eco, st):
			if c[2] <= PLAYER["bundle"] * 60.0 * inc:
				for m, n in (missing(eco, st, f, c[3]) or {}).items():
					need[m] = need.get(m, 0) + n
	far = {m: g for m, g in ((m, source(eco, st, f, m, n, mr, inc)) for m, n in need.items()) if g is not None and g != f}
	total = 0.0
	while far:
		g = min(far.values())
		inc_g, mr_g = rates(eco, st, g)
		here = {m: need[m] for m in far if mr_g.get(m, 0.0) > 0.0}
		tg = max(n / mr_g[m] for m, n in here.items())
		kept = sum(n * worth(m) for m, n in here.items())
		st.money += inc_g * tg - kept
		_count(st, inc_g * tg - kept, mr_g, tg, 0.0)
		for m, n in here.items():
			st.store[m] = st.store.get(m, 0) + n
			far.pop(m)
		far = {m: h for m, h in far.items() if h != g}
		st.trips += 1
		total += 2 * ride(eco, st, f, g) + tg
	return total


def choose(eco, st, f, price, inc, mr, blocked):
	worth = lambda m: eco.d["materials"][m]["value"]
	feas = []
	for c in candidates(eco, st):
		need = missing(eco, st, f, c[3])
		if need is None:
			blocked.add((c[1], ",".join(c[3])))
			continue
		trip = 0.0  # pépites longues à miner ici : une redescente probable, comptée en temps
		if any(mr.get(m, 0.0) <= 0.0 or n / mr[m] > PLAYER["local"] for m, n in need.items()):
			trip = 2 * ride(eco, st, f, eco.d["floor_min"]) + PLAYER["local"]
			if c[0] == "up" and eco.up(c[1])["max"] > 1:  # amélioration à niveaux : une redescente en rapporte pour plusieurs
				trip /= PLAYER["stock"]
		feas.append((c, c[2] + sum(n * worth(m) for m, n in need.items()), trip))
	if not feas:
		return None
	near = sum(1 for c, k, trip in feas if trip and k <= PLAYER["bundle"] * 60.0 * inc)  # une descente les sert tous (fetch)
	feas = [(c, k, trip / max(1, near)) for c, k, trip in feas]
	unl = [(c, k) for c, k, _ in feas if is_unlock(eco, st, c) and (st.l(c[1]) == 0 or c[1] == "elevator_speed"
		if c[0] == "up" else k <= PLAYER["forge"] * inc)]
	if unl:
		return min(unl, key=lambda x: x[1])[0]
	rest = max(0.0, price - st.money) + PLAYER["horizon"] * inc
	best, gain, useful = None, 0.0, set()
	for c, k, trip in feas:
		inc2 = rates(eco, bought(st, c), f)[0]
		if inc2 > inc:
			useful.add(c[1])
			g = rest * (1.0 / inc - 1.0 / inc2) - k / inc - trip  # temps gagné, coût et redescente compris
			if g > gain:
				best, gain = c, g
	if best:
		return best
	cheap = [(c, k) for c, k, trip in feas
		if k + trip * inc <= PLAYER["ar" if c[1].startswith("ar_") else "cheap" if c[1] in useful else "cheap_idle"] * 60.0 * inc]
	return min(cheap, key=lambda x: x[1])[0] if cheap else None


def wait(eco, st, f, money, frags, inc, mr, stock=1):
	"""Attend d'avoir money et les pépites : temps passé (épreuves compris). Les pépites voulues vont au stockage."""
	worth = lambda m: eco.d["materials"][m]["value"]
	trials, ev, every = eco.spec(f).get("trial", 0) > 0, eco.d["trials"], PLAYER["trial_every"]
	kinds = eco.trial_kinds(f) if trials else []  # tirées au hasard selon leur poids : la moyenne pondérée de l'étage
	weight = {k: ev[k].get("weight", 1) for k in kinds}
	total_w = sum(weight.values()) or 1.0
	ev_time = sum(TRIALS[k][0] * weight[k] for k in kinds) / total_w
	ev_win = sum(TRIALS[k][1] * weight[k] for k in kinds) / total_w
	total = fetch(eco, st, f, frags, inc, mr, stock)
	while total < 1e6:  # au-delà, l'étage est de toute façon hors cible
		need = missing(eco, st, f, frags) or {}
		kept = sum(n * worth(m) for m, n in need.items())
		t = max([max(0.0, money + kept - st.money) / inc] + [n / mr[m] for m, n in need.items()])
		if trials and st.idle + t >= every:  # une épreuve tombe avant : on avance jusqu'à lui, puis on reprend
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
		st.idle += t if trials else 0.0
		return total + t
	return total


def play_floor(eco, st, f, price, log=None, blocked=None, limit=math.inf):
	"""Joue l'étage f jusqu'à prendre l'ascenseur au prix donné ; renvoie le temps passé (s), ou dès qu'il passe limit."""
	st.top = max(st.top, f)
	if eco.spec(f).get("boss"):
		return eco.boss_time(f) + ride(eco, st, f, f + 1)
	eco.d["elevator_prices"][str(f)] = price  # le gain d'une épreuve en dépend (prix essayé par --solve)
	st.mk = market(eco, st, f)
	t, blocked = 0.0, blocked if blocked is not None else set()
	for _ in range(2000):
		inc, mr = rates(eco, st, f)
		c = choose(eco, st, f, price, inc, mr, blocked)
		if c is None:
			t += wait(eco, st, f, price, {}, inc, mr)
			st.money -= price
			return t + ride(eco, st, f, f + 1)
		again = c[0] == "up" and eco.up(c[1])["max"] > 1  # amélioration à niveaux : on redescend pour plusieurs
		t += wait(eco, st, f, c[2], c[3], inc, mr, PLAYER["stock"] if again else 1)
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


def solve_price(eco, st, f, extra=0.0, floor=1.0):
	"""Prix qui fait durer l'étage f son temps visé, extra (s) déjà compté : le plus haut d'une gamme de prix (pas de
	STEP, depuis floor, le prix de l'étage d'avant : les prix ne baissent pas en montant) qui tient la durée. La durée ne
	croît pas toujours avec le prix (un gros achat devient rentable), d'où un balayage plutôt qu'une dichotomie."""
	goal, best, p, over = target(st.phase, f) - extra, max(1.0, floor), max(1.0, floor), 0
	while p < 1e10 and over < OVER:
		t = play_floor(eco, st.clone(), f, p, limit=2 * goal)
		if t <= goal:
			best, over = p, 0
		else:
			over += 1
		p *= STEP
	return nice(best)


STEP = 1.1
OVER = 24  # prix essayés au-delà du dernier qui tenait : un gros achat devenu rentable allonge l'étage un temps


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
		if c.get("group"):  # missions du groupe : le joueur moyen joue seul
			continue
		fr = c.get("from", eco.d["floor_min0"])
		at = tuple(fr) if isinstance(fr, list) else (1, fr)
		if c["tier"] >= 6:  # de fin de phase (tous les minerais, boss en vitesse) : payées à son dernier étage
			at = (at[0], eco.d["last_floor"] - 1)
		if at != (phase, f) or ("needs" in c and st.l(c["needs"]) <= 0):
			continue
		r = m["feat_rewards"][str(c["tier"])]
		out += PLAYER["feats_done"] * (r.get("money", 0) + r.get("count", 0) * eco.base["materials"].get(r.get("ore"), {"value": 0})["value"])
	return out


def snapshot(eco, st, phase, f, floors):
	"""Partie du joueur moyen à son arrivée sur l'étage f, pour la console (floor auto) : argent, pioche, améliorations,
	stockage, et son carnet (Journal) : missions globales réclamées, totaux de la partie, chiffres des étages joués."""
	m = eco.base["missions"]
	done = [(c["tier"], k) for k, c in m["feats"].items() if feat_from(eco, c) < (phase, f)
		and not c.get("group") and ("needs" not in c or st.l(c["needs"]) > 0)]
	feats = [k for _, k in sorted(done)[: roundi(PLAYER["feats_done"] * len(done))]]  # les plus dures restent à faire
	played = {k: d for k, d in floors.items() if k < (phase, f)}
	tot = lambda key: sum(d[key] for d in played.values())
	claims = sum(1 for (p, g), d in played.items() if not d["boss"] and (p, g) >= feat_from(eco, {"from": eco.base["unlocks"]["missions"]}))
	totals = {"break": tot("mined") / nuggets(eco), "sell": tot("sell"), "earn": tot("earn"), "trial": tot("trial"),
		"boss": tot("boss"), "buy": tot("buy"), "clear": sum(d["clear"] for d in played.values()),
		"claim": roundi(claims * PLAYER["contracts_done"] * m["per_floor"]) + len(feats)}
	return {"money": max(0, int(st.money)), "pickaxe": st.tier, "upgrades": {k: v for k, v in sorted(st.lv.items()) if v > 0},
		"storage": {m: int(n) for m, n in sorted(st.store.items()) if int(n) > 0}, "feats": feats,
		"totals": {k: roundi(v) for k, v in totals.items() if v >= 0.5},
		"floors": {"%d:%d" % k: {"b": roundi(d["mined"] / nuggets(eco)), "s": roundi(d["sell"]), "m": roundi(d["earn"]), "t": roundi(d["time"])}
			for k, d in sorted(played.items()) if not d["boss"]}}


def feat_from(eco, c):
	"""Étage d'ouverture d'une mission globale (Missions.feat_from) : (phase, étage)."""
	fr = c.get("from", eco.d["floor_min0"])
	return (fr[0], fr[1]) if isinstance(fr, list) else (1, fr)


def _count(st, sold, mr, t, won):
	"""Ce que fait le joueur pendant t (--missions) : argent des ventes, pépites vendues et tirées, épreuves gagnées."""
	worth = sum(mr.values()) or 1.0
	st.tally["earn"] += sold
	st.tally["mined"] += worth * t
	st.tally["sell"] += max(0.0, sold) / max(1e-9, st.tally.get("_value", 1.0))
	st.tally["trial"] += won


# Mission globale (son genre) -> ce qui la fait avancer, par étage (--missions) ; les autres genres ne sont pas simulés.
NATURAL = {
	"earn": lambda d, eco, f: d["earn"],
	"sell": lambda d, eco, f: d["sell"],
	"break": lambda d, eco, f: d["mined"] / nuggets(eco),
	"clear": lambda d, eco, f: d["mined"] / nuggets(eco) / max(1, eco.blocks(f)),
	"trial": lambda d, eco, f: d["trial"],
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
		fr = c.get("from", base["phases"]["1"]["floor_min"])
		ph, f0 = (fr[0], fr[1]) if isinstance(fr, list) else (1, fr)
		eco.set_phase(ph)
		nat = sum(NATURAL[kind](d, eco, f) for (p, f), d in floors.items() if p == ph and f >= f0) if kind in NATURAL else None
		goal = c.get("goal", 1)
		print("%-12s %4d  P%d %4d  %10s  %10s  %s" % (fid, c["tier"], ph, f0, "{:,}".format(goal).replace(",", " "),
			"-" if nat is None else "{:,}".format(int(nat)).replace(",", " "), "-" if not nat else "%3.0f %%" % (100.0 * goal / nat)))


def run(base, solve=False, buys=False, states=None, floors=None):
	floors = {} if floors is None else floors  # chiffres de chaque étage joué (--missions, --states)
	eco, st = Eco(base), State()
	prices, total = {}, 0.0
	print("étage  prix ascenseur  temps (visé)   revenu/min  argent  achats")
	for phase in range(1, 4):
		if phase > 1:
			if not eco.base["phases"].get(str(phase)):
				break
			total += PLAYER["surface"]
			st.phase, st.top, st.idle, st.trips_phase = phase, -999, 0.0, st.trips
			eco.set_phase(phase)
			st.x = {}
			if eco.d.get("reset"):  # la progression repart de zéro (GameState._reset_progress)
				st.lv, st.tier, st.store, st.money = {}, 0, {}, 0.0
		prices[phase], gift, start, trips0, earn0, mtrips0 = {}, 0.0, total, st.trips, st.tally["earn"], st.mtrips
		for f in range(eco.d["floor_min"], eco.d["last_floor"] + 1):
			bonus = missions_bonus(eco, st, phase, f - 1) if f > eco.d["floor_min"] else 0.0
			st.money += bonus
			gift += bonus
			if states is not None:
				states.setdefault(str(phase), {})[str(f)] = snapshot(eco, st, phase, f, floors)
			boss = eco.spec(f).get("boss")
			intro = PLAYER["intro"] if f == eco.d["floor_min"] and phase == 1 else 0.0
			last = max([1.0] + list(prices[phase].values()))
			price = 0 if boss else (solve_price(eco, st, f, intro, last) if solve else eco.price(f))
			if not boss:
				prices[phase][str(f)] = price
			log, blocked = [], set()
			before, trips = dict(st.tally), st.trips
			spec = eco.spec(f)
			total_q = sum(spec["ores"].values())
			st.tally["_value"] = sum(q / total_q * eco.d["materials"][m]["value"] for m, q in spec["ores"].items())
			t = play_floor(eco, st, f, price, log, blocked) + intro
			floors[(phase, f)] = {k: st.tally[k] - before.get(k, 0.0) for k in ("earn", "sell", "mined", "trial")}
			floors[(phase, f)]["boss"] = 1 if boss else 0
			floors[(phase, f)]["buy"] = len(log)
			floors[(phase, f)]["time"] = t
			cells = eco.blocks(f)
			floors[(phase, f)]["clear"] = 0 if boss else floors[(phase, f)]["mined"] / nuggets(eco) / cells
			total += t
			inc = rates(eco, st, f)[0] * 60 if not boss else 0
			goal = "boss" if boss else "%5.1f" % (target(phase, f) / 60)
			if not boss and t > target(phase, f) * 1.1:
				goal += " TROP LONG : achats trop chers pour cet étage"
			print("P%d %3d  %12s  %5.1f (%s)  %10s  %6d  %s" % (phase, f, "-" if boss else "{:,}".format(int(price)).replace(",", " "),
				t / 60, goal, "{:,}".format(int(inc)).replace(",", " "), st.money, ", ".join(log) if buys else len(log))
				+ ("  (redescentes : %d)" % (st.trips - trips) if st.trips > trips else "")
				+ ("" if boss or st.mk == 1.0 else "  bourse ×%.2f" % st.mk))
			if blocked and buys:
				print("         bloqués faute de minerai : " + ", ".join(sorted("%s (%s)" % b for b in blocked)))
		if states is not None:
			states[str(phase)]["0"] = snapshot(eco, st, phase, 0, floors)
		earned = st.tally["earn"] - earn0 + gift
		print("Phase %d : %.0f min (cumul %.0f), %d redescentes (+ %d cycles vendus plus bas), argent gagné %s (missions : %s), cumul %s" % (phase,
			(total - start) / 60, total / 60, st.trips - trips0, st.mtrips - mtrips0, "{:,}".format(int(earned)).replace(",", " "),
			"{:,}".format(int(gift)).replace(",", " "), "{:,}".format(int(st.tally["earn"])).replace(",", " ")))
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
