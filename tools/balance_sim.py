#!/usr/bin/env python3
"""Simulation d'équilibrage de Gruvalt (data/balance.json).

Un joueur moyen joue étage par étage : il casse, transporte et vend ; il achète les déblocages dès qu'ils sont là, les
améliorations qui se remboursent vite et ce qui ne coûte presque rien, puis l'ascenseur. Les pépites demandées par un
achat partent au stockage au lieu d'être vendues ; celles qui sont rares à son étage, il redescend les chercher là où
elles abondent, si l'aller-retour en ascenseur vaut le coup (redescentes). Rapport : temps estimé par étage, achats
faits, redescentes, achats bloqués faute d'un minerai dans la mine de la phase.

Bourse et machine à sous comprises : il redescend vendre quand ça rapporte nettement plus, pénuries comprises (market), et
joue à chaque recharge, mise au maximum (slot_rate). Il finit les missions de chaque étage, payées en cours de route, et les
globales au fil de la partie (balance_missions). Modèle volontairement simple : les chiffres du joueur (PLAYER) sont à recaler
d'après les tests.

    python3 tools/balance_sim.py                   # rapport avec les prix actuels
    python3 tools/balance_sim.py --solve           # prix d'ascenseur qui tiennent les durées visées (TARGETS)
    python3 tools/balance_sim.py --solve --write   # et les écrit dans balance.json, avec les mises et la table « work »
    python3 tools/balance_sim.py --lazy            # ce que coûte d'ignorer les missions d'étage, puis toutes
    python3 tools/balance_sim.py --buys            # détail des achats, étage par étage
    python3 tools/balance_sim.py --states          # écrit data/dev_states.json (console : floor auto)
    python3 tools/balance_sim.py --recap           # écrit docs/EQUILIBRAGE.md
    python3 tools/balance_sim.py --bonus           # fréquence et gain des bonus, étage par étage, abus de la vente ×1,5
    python3 tools/balance_sim.py --missions        # paliers des missions globales : part de la phase, étage où ils sont finis
"""
import argparse
import copy
import functools
import itertools
import json
import math
import multiprocessing
import re
from pathlib import Path

import balance_bonus
import balance_missions

BALANCE = Path(__file__).resolve().parent.parent / "data" / "balance.json"
STATES = BALANCE.parent / "dev_states.json"

# Durée visée (minutes) du premier et du dernier étage de mine de chaque phase, et courbe entre les deux (1 : ligne droite ; moins :
# monte surtout au début, là où s'ouvrent les gros achats) : jamais un étage plus court que celui d'en dessous. Les boss
# durent leur combat. Phases visées : ~1 h 30, ~3 h, 7 h à 8 h.
TARGETS = {1: (4.9, 10.0, 1.0), 2: (4.5, 9.5, 0.6), 3: (7.0, 17.5, 0.8)}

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
	"scoop": 0.8,  # part des pépites portées au seau tant que l'aspistolet n'est pas acheté (missions globales)
	"market_margin": 1.1,  # Bourse : il ne redescend vendre plus bas que si ça rapporte au moins ça de plus qu'ici (la
	# marge du conseil du terminal, market.advice) ; il y reste le temps d'une pénurie (market.shortage.last)
	"slot_walk": 8,  # machine à sous : aller jusqu'à elle et revenir (s)
	"slot_pull": 1.3,  # et, par coup, en plus des rouleaux : tirer le levier, voir le résultat
	"slot_late": 20,  # temps qu'il met à y retourner une fois rallumée
	"auto_block": 0.7,  # frappe continue : part du temps de visée et de placement par bloc qui reste
	"splash_side": 2.0,  # amplitude : voisins (côtés) encore là en moyenne, frappés à la chance de l'amélioration
	"splash_corner": 1.6,  # et diagonales (phase 3)
	"column_rest": 0.6,  # percée : part de la colonne encore debout au coup qui la brise (hauteur moyenne - 1)
	"layer_rest": 0.35,  # séisme : part des cases de la grille qui ont un bloc à la hauteur du coup
	"shake": 0.5,  # seau : part du versement où il est secoué (débit plein de bucket_pour, sinon mi-chemin du niveau d'avant)
}
## Par épreuve (Trials.KINDS) : durée moyenne, alerte, préparation et résultat compris (s), part gagnée.
TRIALS = {
	"moves": (32, 0.85), "colors": (42, 0.8), "fill": (40, 0.8), "pressure": (36, 0.65), "targets": (37, 0.65),
	"dino": (39, 0.75), "rain": (40, 0.6), "freeze": (55, 0.6), "anomaly": (35, 0.6), "echo": (87, 0.65), "lasers": (50, 0.6), "flight": (45, 0.6), "gas": (55, 0.6), "stealth": (100, 0.55), "flood": (60, 0.55), "sort": (67, 0.6), "cube": (115, 0.65),
}
SLABS = 1.5  # dalles cassées dans une mission chronométrée, au plus : aux premiers étages, elles sont petites
NUGGETS = 7  # pépites par bloc, par défaut (Blocks : block_loot de la phase, voir nuggets())
SPACING = 16.0  # Shaft.PACE : durée d'un étage à la vitesse 1 (s)
ROOM_SCALE, MOUTH = 3.0, 1.3  # MineFloor.ROOM_SCALE, profondeur du collecteur (Collector.D)
TABS = {"bucket": "bucket", "bucket_size": "bucket", "bucket_grab": "bucket", "bucket_reach": "bucket", "bucket_pour": "bucket", "vacuum": "vacuum", "suction": "vacuum", "range": "vacuum",
	"send": "vacuum", "throw_range": "vacuum", "backpack": "backpack", "backpack_size": "backpack",
	"slot": "slot", "slot_speed": "slot", "slot_cool": "slot",
	"slot_bet": "slot", "slot_heat": "slot", "elevator_speed": "elevator", "elevator_down": "elevator",
	"elevator_up": "elevator", "roombot": "roombot", "roombot_count": "roombot", "pick_auto": "pick_auto",
	"splash": "splash", "fuse": "fuse", "pick_column": "pick_column", "pick_layer": "pick_layer",
	"roombot_size": "roombot", "roombot_speed": "roombot", "roombot_brain": "roombot",
	"ar_glasses": "ar_glasses", "ar_alerts": "ar_glasses", "ar_missions": "ar_glasses", "ar_market": "ar_glasses", "ar_needs": "ar_glasses", "ar_boss": "ar_glasses", "ar_bonus": "ar_glasses"}
NEEDS = {"ar_alerts": "ar_glasses", "ar_missions": "ar_glasses", "ar_market": "ar_glasses", "ar_needs": "ar_glasses", "ar_boss": "ar_glasses", "ar_bonus": "ar_glasses", "fuse": "vacuum", "bucket_grab": "bucket", "bucket_reach": "bucket", "bucket_pour": "bucket", "bucket_size": "bucket", "suction": "vacuum", "range": "vacuum",
	"send": "vacuum", "throw_range": "vacuum", "backpack": "vacuum", "backpack_size": "backpack",
	"slot_speed": "slot", "slot_bet": "slot", "slot_heat": "slot", "slot_cool": "slot", "roombot_count": "roombot", "roombot_size": "roombot",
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
		self.known = {}  # valeurs d'amélioration et revenus déjà calculés : le solveur les redemande sans cesse
		# balance_missions : missions ignorées, faits comptés, et paliers des globales suivis un par un (inutile aux prix)
		self.skip, self.counted, self.follow = set(), NATURAL, False
		self.set_phase(1)

	def set_phase(self, p):
		self.phase = p
		self.d = dict(self.base)
		self.d.update(self.base["phases"][str(p)])  # chaque phase, la 1 comprise, dans phases.<n>
		self.d["floor_min0"] = self.base["phases"]["1"]["floor_min"]
		self.mines = [f for f in range(self.d["floor_min"], self.d["last_floor"] + 1) if not self.spec(f).get("boss")]
		self.plans = {f: self.plan(f) for f in self.mines}

	def spec(self, f):
		return self.d["floors"][str(f)]

	def plan(self, f):
		"""Ce qui ne change pas d'un étage : cases, blocs, part de chaque minerai (lu à chaque calcul de revenu)."""
		ores = self.spec(f)["ores"]
		total = sum(ores.values())
		return self.spec(f)["grid"], self.blocks(f), {m: q / total for m, q in ores.items()}

	def slot_bet(self, top):
		"""SlotOdds.ceiling, sans l'amélioration : mise maximale, étage top atteint."""
		return max([0] + [b for f, b in self.d.get("slot_bets", {}).items() if top >= int(f)])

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
		key = (i, lvl, pick)
		if key not in self.known:
			self.known[key] = self._value(i, lvl, pick)
		return self.known[key]

	def _value(self, i, lvl, pick):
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


# Ce que le modèle compte (Journal.record) ; « floors » : étages dont toutes les missions sont finies.
NATURAL = ("earn", "sell", "break", "clear", "trial", "boss", "buy", "short", "spin", "roombot", "scoop", "store", "floors")


class State:
	def __init__(self):
		self.money, self.tier, self.phase, self.top, self.idle, self.trips, self.trips_phase = 0.0, 0, 1, -999, 0.0, 0, 0
		self.lv, self.store = {}, {}
		# Bourse : cotes, facteur de revenu de l'étage, redescentes utiles pour vendre, temps écoulé dans la phase (s).
		self.x, self.mk, self.mtrips, self.clock, self.short = {}, 1.0, 0.0, 0.0, []
		# Depuis le début de la partie : pépites tirées, étages de mine joués, argent des missions, et ce que comptent les
		# missions globales (NATURAL).
		self.tally = dict.fromkeys(("mined", "passed", "gift") + NATURAL, 0.0)
		# Missions (balance_missions.plan) : versements à venir sur l'étage et temps qu'on y a passé (s) ; paliers réclamés de
		# chaque globale, et l'étage où chacun s'est ouvert, puis fini. Remplacés, jamais modifiés : les copies les partagent.
		self.due, self.el = [], 0.0
		self.feats, self.seen, self.claimed = {}, {}, {}

	def l(self, i):
		return self.lv.get(i, 0)

	def clone(self):  # bien plus rapide que copy.deepcopy, appelé à chaque achat envisagé
		s = copy.copy(self)
		s.lv, s.store, s.tally, s.x = dict(self.lv), dict(self.store), dict(self.tally), dict(self.x)
		s.short = [list(k) for k in self.short]
		return s


def available(eco, st, tab):
	p, f = eco.unlock_at(tab)
	return st.phase > p or (st.phase == p and st.top >= f)


def can_upgrade(eco, st, i):
	if i in TABS and not available(eco, st, TABS[i]) or not available(eco, st, i):  # l'onglet, puis l'amélioration elle-même
		return False
	return (i not in NEEDS or st.l(NEEDS[i]) > 0) and st.l(i) < eco.cap(i, st.phase, st.top)


def rates(eco, st, f):
	"""Revenu ($/s) et pépites par seconde de chaque minerai, sur l'étage f ; par seconde aussi, ce que comptent les missions en
	passant : tirages de la machine à sous, pépites vidées par les Roombots, portées au seau ; et la durée d'une dalle (s)."""
	key = (eco.phase, f, st.tier, st.mk, eco.slot_bet(st.top) if st.l("slot") > 0 else 0, frozenset(st.lv.items()),
		balance_bonus.kinds(eco, st, f))
	if key not in eco.known:
		eco.known[key] = _rates(eco, st, f)
	return eco.known[key]


def _rates(eco, st, f):
	mats, ores = eco.d["materials"], eco.plans[f][2]
	worth = sum(q * mats[m]["value"] for m, q in ores.items()) * st.mk  # cours de la Bourse : market()
	per_s, slab, bots, _ = _flow(eco, st, f)
	more, cash = balance_bonus.gain(eco, st, f, lambda k: _flow(eco, st, f, k)[:2], target(eco, f))
	per_s *= 1.0 + more
	worth *= (1.0 + cash) / (1.0 + more)
	won, busy = slot_rate(eco, st)
	if won > per_s * worth * busy:  # sinon il ne perd pas son temps au levier
		per_s *= 1.0 - busy
		slab /= 1.0 - busy
	else:
		won = 0.0
	n, _, every = slot_session(eco, st)
	scoop = per_s * PLAYER["scoop"] if st.l("bucket") > 0 and st.l("vacuum") == 0 else 0.0
	return per_s * worth + won, {m: per_s * q for m, q in ores.items()}, {"spin": n / every if won else 0.0, "roombot": per_s * bots, "scoop": scoop}, slab


def _dig(eco, st, f, bonus=""):
	"""Minage d'un bloc de l'étage f (s), le temps de le viser compris."""
	P, d, B = PLAYER, eco.d, eco.base["bonuses"]
	v = lambda i: eco.value(i, st.l(i), st.tier)
	n, blocks, ores = eco.plans[f]
	mats = d["materials"]
	hits = sum(q * max(1, mats[m]["hits"] - st.tier) for m, q in ores.items())
	sp = v("splash") if "splash" in d["upgrades"] else 0.0  # chaque coup frappe aussi des voisins (BlockSplash)
	spread = 1.0 + min(sp, 1.0) * P["splash_side"] + min(max(sp - 1.0, 0.0), 1.0) * P["splash_corner"]
	aim = P["block"] * (P["auto_block"] if st.l("pick_auto") > 0 else 1.0)
	col = v("pick_column") if "pick_column" in d["upgrades"] else 0.0  # percée : un coup brise parfois toute la colonne
	rest = P["column_rest"] * max(blocks / float(n * n) - 1.0, 0.0)
	lay = v("pick_layer") if "pick_layer" in d["upgrades"] else 0.0  # séisme : toute la couche
	swing = d["swing_cooldown"] / v("swing") / (B["frenzy"]["power"] if bonus == "frenzy" else 1.0)
	mine = swing / (spread / hits + col * (1.0 + rest) + lay * P["layer_rest"] * n * n) + aim
	if bonus == "column":
		mine = min(mine, (max(swing, B["column"]["every"]) + aim) * n * n / blocks)
	return mine


def _bag(eco, st):
	"""Aspistolet : places du sac (sac à dos compris), et pépites fondues dans chacune, sorties en une (fusion)."""
	v = lambda i: eco.value(i, st.l(i), st.tier)
	places = eco.d["vacuum_bag"] + (int(v("backpack_size")) if st.l("backpack") > 0 else 0)
	return places, max(1, int(v("fuse"))) if "fuse" in eco.d["upgrades"] else 1


def bests(eco, st, f):
	"""Au mieux, avec les outils du moment (missions chronométrées, goals.rush et burst) : blocs cassés sans rien faire d'autre, la
	dalle suivante attendue ; pépites vendues d'un sac plein à l'aspistolet, ou d'un seau."""
	goals, v = eco.base["missions"]["goals"], lambda i: eco.value(i, st.l(i), st.tier)
	mine, blocks = _dig(eco, st, f), eco.plans[f][1]
	rush = min(goals["rush"]["time"] / (mine + (eco.d["slab_delay"] + PLAYER["drop"]) / blocks), SLABS * blocks)
	burst, span = 0.0, goals["burst"]["time"]
	if st.l("bucket") > 0:
		burst = min(int(v("bucket_size")), v("bucket_pour") * span)
	if st.l("vacuum") > 0:
		places, k = _bag(eco, st)
		shots = 0
		while shots < places and send_time(eco.d["send_start"], tuple(eco.d["send_ramp"]), v("send"), shots + 1) <= span:
			shots += 1
		burst = max(burst, shots * k)
	return rush, burst


def _flow(eco, st, f, bonus=""):
	"""Pépites par seconde à l'étage f, durée d'une dalle (s), part des Roombots, voyage de l'aspistolet (pépites, durée) ;
	bonus : pendant ce bonus (Bonuses)."""
	P, d = PLAYER, eco.d
	B = eco.base["bonuses"]
	v = lambda i: eco.value(i, st.l(i), st.tier)
	blocks = eco.plans[f][1]
	mine = _dig(eco, st, f, bonus)
	NUG = nuggets(eco)
	# Distances : la grille au centre, le collecteur contre le mur ; salle de la phase 1 partout (MineFloor.ROOM_HALF), et
	# collecteur sans amélioration : il n'aspire que devant sa bouche, tout s'y porte.
	r = (3 / 2.0 + 5.0) * ROOM_SCALE
	far = r - MOUTH
	mouth, auto = 1.0, 0.0
	pace = P["walk"] * (B["haste"]["power"] if bonus == "haste" else 1.0)
	walk = lambda dist: 2.0 * max(0.0, dist) / pace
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
	haul = (1.0, math.inf)
	if st.l("vacuum") > 0:
		places, k = _bag(eco, st)
		power = 1.0
		if bonus == "vacuum":  # sac sans fond : la dalle entière en un voyage
			power, places = B["vacuum"]["power"] ** 2, max(places, math.ceil(blocks * NUG / k))
		c = places * k
		suck = min(P["suck_cap"], P["suck"] * v("range") * v("suction") * power)
		expel = send_time(d["send_start"], tuple(d["send_ramp"]), v("send"), places)
		shot = v("throw_range") * 1.3 * mouth
		haul = (c, walk(far - shot) + c / suck + expel + 0.8)
		best = min(best, haul[1] / c)
	if bonus == "sweep":  # rien à porter
		best = 0.0
	slab = 0.0 if bonus == "pour" else d["slab_delay"] + P["drop"]
	bots = 0.0  # part des pépites que ramassent les Roombots, au plus BOT_SHARE
	if st.l("roombot") > 0:
		c, speed = v("roombot_size"), v("roombot_speed")
		trip = c * BOT_GAP[min(int(v("roombot_brain")), len(BOT_GAP) - 1)] / speed + 2.0 * far / speed + BOT_DUMP
		made = NUG / mine  # pépites tirées par seconde de minage
		bots = min(BOT_SHARE, v("roombot_count") * c / trip / made)
	t = blocks * (mine + NUG * best * (1.0 - auto) * (1.0 - bots)) + slab
	return blocks * NUG / t * P["efficiency"], t / P["efficiency"], bots, haul


def slot_return(eco):
	"""Gain moyen d'un coup, × la mise (SlotOdds.payout)."""
	d = eco.d["slot"]
	total = sum(s["weight"] for s in d["symbols"].values())
	out = 0.0
	for line in itertools.product(d["symbols"], repeat=3):
		part = math.prod(d["symbols"][s]["weight"] / total for s in line)
		if line[0] == line[1] == line[2]:
			out += part * d["symbols"][line[0]]["three"]
		elif all(s.startswith("bar") for s in line):
			out += part * d["any_bars"]
		else:
			out += part * d["cherries"][line.count("cherry")]
	return out


def slot_session(eco, st):
	"""Machine à sous : coups d'une session, temps qu'elle prend et temps d'une session à la suivante (s)."""
	n = eco.value("slot_heat", st.l("slot_heat"))
	spin = eco.d["slot"]["spin_time"] / eco.value("slot_speed", st.l("slot_speed")) + PLAYER["slot_pull"]
	play = PLAYER["slot_walk"] + n * spin
	return n, play, eco.value("slot_cool", st.l("slot_cool")) + PLAYER["slot_late"] + play


def slot_rate(eco, st):
	"""Machine à sous jouée à chaque recharge, mise au maximum : argent gagné par seconde, part du temps passée devant."""
	if st.l("slot") == 0:
		return 0.0, 0.0
	n, play, every = slot_session(eco, st)
	if not hasattr(eco, "luck"):
		eco.luck = slot_return(eco)
	bet = eco.slot_bet(st.top) * eco.value("slot_bet", st.l("slot_bet"))
	return n * bet * (eco.luck - 1.0) / every, play / every


def fair_bet(eco, st, f):
	"""Mise maximale qui fait ajouter SLOT_GAIN au revenu de l'étage f par la machine à sous, au niveau de ses améliorations."""
	bare = st.clone()
	bare.lv["slot"], bare.mk = 0, 1.0
	n, play, every = slot_session(eco, st)
	inc = rates(eco, bare, f)[0]
	return inc * (SLOT_GAIN * every + play) / (n * (slot_return(eco) - 1.0) * eco.value("slot_bet", st.l("slot_bet")))


@functools.lru_cache(maxsize=None)
def send_time(start, doubling, top, shots):
	"""Player.send_gap : temps pour expulser shots pépites ; cadence de 1 / send_start à top, d'un même facteur par
	seconde, en send_ramp[0] + send_ramp[1] s par doublement."""
	low = min(1.0 / start, top)
	ramp = doubling[0] + doubling[1] * math.log2(top / low)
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
	"""Bourse (Market, Shortage, MarketAdvice) à l'arrivée sur l'étage f, pour le temps qu'il doit durer (target) : facteur de
	revenu moyen (st.mk) et pénuries qui le font redescendre (st.mtrips), une cote par minerai tenue d'un étage à l'autre (st.x). Le joueur
	mine ici, ou descend le temps d'une pénurie là où ça rapporte market_margin de plus, trajet compris."""
	c, mats = eco.base["market"], eco.d["materials"]
	span = target(eco, f)
	start, st.clock, st.mk = st.clock, st.clock + span, 1.0
	if st.phase == 1 and f < eco.base["unlocks"]["market"]:
		return
	k = min(st.phase, len(c["amplitude"])) - 1
	amp, cyc, stay = c["amplitude"][k], c["cycle"], c["shortage"]["last"] * c["cycle"]
	low = [g for g in eco.mines if g <= f]
	base = {g: {m: r * mats[m]["value"] for m, r in rates(eco, st, g)[1].items()} for g in low}  # $/s au prix de base
	reach = {m for g in low for m in base[g]}
	left = {g: 1.0 if g == f else max(0.0, 1.0 - 2.0 * ride(eco, st, f, g) / stay) for g in low}  # part du temps qui reste pour miner
	normal, earned, t = sum(base[f].values()), 0.0, start
	while t < start + span - 1e-6:
		end = min(start + span, (math.floor(t / cyc + 1e-9) + 1) * cyc)  # jusqu'au prochain cours
		cote = {m: 1.0 + x * amp[0 if x < 0.0 else 1] for m, x in st.x.items()}
		sold = {}
		away = set()  # pénuries qui valent la redescente
		for part, short in shortages(st):
			price = dict(cote, **{short: max(c["shortage"]["mult"][k], cote.get(short, 1.0))}) if short else cote
			gain = {g: left[g] * sum(v * price.get(m, 1.0) for m, v in base[g].items()) for g in low}
			at = max(low, key=lambda g: gain[g])
			if gain[at] <= gain[f] * PLAYER["market_margin"]:
				at = f
			elif short:
				away.add(short)
			earned += part * gain[at] * (end - t)
			if short:
				st.tally["short"] += part * left[at] * base[at].get(short, 0.0) / mats[short]["value"] * (end - t)
			for m, v in base[at].items():
				sold[m] = sold.get(m, 0.0) + part * v * price.get(m, 1.0)
		for one in st.short:  # chacune comptée une fois
			new = [m for m in one[2] if m in away and m not in one[3]]
			st.mtrips += len(new) / max(1, len(one[2])) / len(st.short)
			one[3] = one[3] + tuple(new)
		if cyc - (end + 1e-6) % cyc > cyc - 1e-3:  # un cycle tombe : nouvelles cotes, puis pénuries (Market.cycle)
			total = sum(sold.values())
			for m in set(st.x) | reach:
				x = st.x.get(m, 0.0) * (1.0 - c["recovery"]) - c["saturation"] * max(0.0, sold.get(m, 0.0) / total - c["share"])
				st.x[m] = min(2.0, max(-1.0, x + (c["demand"] if m in reach and m not in sold else 0.0)))
			cote = {m: 1.0 + x * amp[0 if x < 0.0 else 1] for m, x in st.x.items()}
			turn(eco, st, short_ores(eco, st, f, cote, left))
		t = end
	st.mk = earned / (normal * span)


def turn(eco, st, ores):
	"""Shortage.turn : les pénuries avancent d'un cycle ; ores, les minerais qui peuvent en ouvrir une (aucun face à un boss).
	D'une partie à l'autre, elles ne tombent pas au même étage : plusieurs horloges, un peu plus lentes ou plus rapides (SPREAD), et
	la moyenne des minerais possibles, plutôt qu'un tirage qui ferait sauter la durée d'un étage."""
	sh = eco.base["market"]["shortage"]
	every = sh["every"][min(st.phase, len(sh["every"])) - 1]
	if every <= 0:
		return
	if not st.short:  # une horloge : [cycles avant la suivante, cycles qui restent, minerais, ceux qui l'ont fait redescendre]
		st.short = [[every * k, 0, (), ()] for k in SPREAD]
	new = []
	for k, (wait_for, last, m, gone) in zip(SPREAD, st.short):
		wait_for, last = wait_for - 1, max(0, last - 1)
		if last == 0 and wait_for < 0.5 and ores:
			new.append([max(0.0, every * k + min(0.0, max(-0.5, wait_for))), sh["last"], tuple(ores), ()])
		else:
			new.append([max(0.0, wait_for), last, m if last else (), gone])
	st.short = new


def shortages(st):
	"""Part du temps passée sous chaque pénurie : (part, minerai, ou None sans pénurie)."""
	out = {}
	for _, _, ores, _ in st.short or [(0, 0, (), ())]:
		for m in ores or [None]:
			out[m] = out.get(m, 0.0) + 1.0 / (max(1, len(ores)) * max(1, len(st.short)))
	return [(part, m) for m, part in out.items()]


def short_ores(eco, st, f, cote, left):
	"""Shortage.candidates : minerais dont la pénurie vaudrait une redescente, au prix moyen d'une pépite de chaque étage."""
	sh = eco.base["market"]["shortage"]
	mats, gain, times = eco.d["materials"], sh["gain"], sh["mult"][min(st.phase, len(sh["mult"])) - 1]
	price = lambda m, short: mats[m]["value"] * (max(times, cote.get(m, 1.0)) if m == short else cote.get(m, 1.0))
	mean = lambda g, short: sum(q * price(m, short) for m, q in eco.plans[g][2].items())
	below = [g for g in eco.mines if f - sh["reach"][min(st.phase, len(sh["reach"])) - 1] <= g < f]
	return [m for m in mats if any(mean(g, m) >= max(mean(g, None) * gain, mean(f, m) * gain / max(left[g], 1e-6)) for g in below)]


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
		inc_g, mr_g = rates(eco, st, g)[:2]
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
	need = missing(eco, st, f, frags) or {}
	if all(mr.get(m, 0.0) > 0.0 and n / mr[m] <= PLAYER["local"] for m, n in need.items()):  # vite trouvées ici : il reste
		return 0.0
	need = {m: n * stock for m, n in need.items()}
	if need:
		for c in candidates(eco, st):
			if c[2] <= PLAYER["bundle"] * 60.0 * inc:
				for m, n in (missing(eco, st, f, c[3]) or {}).items():
					need[m] = need.get(m, 0) + n
	far = {m: g for m, g in ((m, source(eco, st, f, m, n, mr, inc)) for m, n in need.items()) if g is not None and g != f}
	total = 0.0
	while far:
		g = min(far.values())
		inc_g, mr_g = rates(eco, st, g)[:2]
		here = {m: need[m] for m in far if mr_g.get(m, 0.0) > 0.0}
		tg = max(n / mr_g[m] for m, n in here.items())
		kept = sum(n * worth(m) for m, n in here.items())
		st.money += inc_g * tg - kept
		_count(st, inc_g * tg - kept, mr_g, tg, 0.0)
		for m, n in here.items():
			st.store[m] = st.store.get(m, 0) + n
			st.tally["store"] += n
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


def trial_mean(eco, f):
	"""Épreuves de l'étage f : durée et part gagnée, moyennes pondérées de celles qu'il tire ; et leur nombre à chaque fois :
	frénésie de salle (TrialFrenzy), débloquée au dernier boss de la phase 2, plus d'épreuves, chacune payée."""
	key = (eco.phase, "trials", f)
	if key not in eco.known:
		ev = eco.d["trials"]
		weight = {k: ev[k].get("weight", 1) for k in eco.trial_kinds(f)}
		total = sum(weight.values()) or 1.0
		more = 1.0 + ev["frenzy"]["chance"] * (ev["frenzy"]["count"] - 1) if eco.phase >= 3 else 1.0
		eco.known[key] = (sum(TRIALS[k][0] * w for k, w in weight.items()) / total, sum(TRIALS[k][1] * w for k, w in weight.items()) / total, more)
	return eco.known[key]


def trial_gap(eco, slab):
	"""Temps moyen d'une épreuve à la suivante (s) : tirée à chaque largage, donc toutes les slab secondes, selon le temps
	passé sans (Trials.chance)."""
	key = ("gap", round(slab))
	if key not in eco.known:
		t, left, mean = 0.0, 1.0, 0.0
		while left > 0.001:
			t += max(slab, 1.0)
			p = max([0.0] + [q for at, q in eco.d["trials"]["chances"] if t >= at])
			mean += left * p * t
			left *= 1.0 - p
		eco.known[key] = mean
	return eco.known[key]


def wait(eco, st, f, money, frags, inc, mr, slab, stock=1):
	"""Attend d'avoir money et les pépites : temps passé (épreuves comprises). Les pépites voulues vont au stockage ; les missions
	finies entre-temps sont versées (st.due)."""
	worth = lambda m: eco.d["materials"][m]["value"]
	ev, trials = eco.d["trials"], eco.spec(f).get("trial", 0) > 0
	every = trial_gap(eco, slab) if trials else math.inf
	total = fetch(eco, st, f, frags, inc, mr, stock)
	st.el += total
	while total < 1e6:  # au-delà, l'étage est de toute façon hors cible
		while st.due and st.due[0][0] <= st.el + 1e-6:
			st.money += st.due[0][1]
			st.tally["gift"] += st.due[0][1]
			st.due = st.due[1:]
		need = missing(eco, st, f, frags) or {}
		kept = sum(n * worth(m) for m, n in need.items())
		t = max([max(0.0, money + kept - st.money) / inc] + [n / mr[m] for m, n in need.items()])
		trial = max(0.0, every - st.idle)  # une épreuve, ou une mission finie, tombe avant : on avance jusque-là, puis on reprend
		dt = min(t, trial, st.due[0][0] - st.el if st.due else math.inf)
		share = need if dt >= t else {m: min(n, mr[m] * dt) for m, n in need.items()}
		sold = inc * dt - sum(q * worth(m) for m, q in share.items())
		st.money += sold
		for m, q in share.items():
			st.store[m] = st.store.get(m, 0) + q
			st.tally["store"] += q
		st.idle += dt if trials else 0.0
		st.el += dt
		total += dt
		if dt >= t:
			_count(st, sold, mr, dt, 0.0)
			return total
		won = 0.0
		if dt >= trial:  # son gain et sa perte se mesurent à la part du prix que paient les ventes (TrialScore.stake)
			spent, win, more = trial_mean(eco, f)
			own = balance_missions.share(eco, f)
			won = win * more
			st.money = st.money * (1.0 - (1.0 - win) * (1.0 - ev["lose_keep"]) * own) + won * ev["reward_share"] * own * eco.price(f)
			st.idle = 0.0
			st.el += spent * more
			total += spent * more
		_count(st, sold, mr, dt, won)
	return total


def arrive(eco, st, f):
	"""Arrivée sur l'étage f : l'étage le plus haut, le cours de la Bourse, les missions à finir ici."""
	st.top = max(st.top, f)
	st.el = 0.0
	if eco.spec(f).get("boss"):
		cyc = eco.base["market"]["cycle"]
		for _ in range(int((st.clock + eco.boss_time(f)) // cyc - st.clock // cyc)):
			turn(eco, st, [])
		st.clock += eco.boss_time(f)
	else:
		st.tally["_value"] = sum(q * eco.d["materials"][m]["value"] for m, q in eco.plans[f][2].items())  # d'une pépite (_count)
		market(eco, st, f)
		inc = rates(eco, st, f)[0]
		twice = eco.base["missions"]["bonus_time"]
		balance_missions.plan(eco, st, f, target(eco, f),
			lambda k: twice * balance_bonus.seconds(eco, k, lambda b: _flow(eco, st, f, b)[:2])[1] * inc)


def play_floor(eco, st, f, price, log=None, blocked=None, limit=math.inf):
	"""Joue l'étage f (arrive déjà fait) jusqu'à prendre l'ascenseur au prix donné ; renvoie le temps passé (s), ou dès
	qu'il passe limit."""
	if eco.spec(f).get("boss"):
		st.tally["boss"] += 1
		return eco.boss_time(f) + ride(eco, st, f, f + 1)
	mined = st.tally["mined"]
	eco.d["elevator_prices"][str(f)] = price  # le gain d'une épreuve en dépend (prix essayé par --solve)
	t, blocked = PLAYER["intro"] if (st.phase, f) == (1, eco.d["floor_min"]) else 0.0, blocked if blocked is not None else set()
	for _ in range(2000):
		inc, mr, side, slab = rates(eco, st, f)
		c = choose(eco, st, f, price, inc, mr, blocked)
		if c is None:
			last = wait(eco, st, f, price, {}, inc, mr, slab)
			t += last
			st.money -= price
			for k, n in side.items():
				st.tally[k] += n * last
			blocks = (st.tally["mined"] - mined) / nuggets(eco)
			st.tally["break"] += blocks
			st.tally["clear"] += blocks / eco.blocks(f)
			st.tally["passed"] += 1
			if balance_missions.opened(eco, f) and "floor" not in eco.skip:
				st.tally["floors"] += 1
			return t + ride(eco, st, f, f + 1)
		again = c[0] == "up" and eco.up(c[1])["max"] > 1  # amélioration à niveaux : on redescend pour plusieurs
		spent = wait(eco, st, f, c[2], c[3], inc, mr, slab, PLAYER["stock"] if again else 1)
		t += spent
		for k, n in side.items():
			st.tally[k] += n * spent
		if t > limit:
			return t
		st.money -= c[2]
		for m, n in c[3].items():
			st.store[m] -= n
		st.__dict__.update(bought(st, c).__dict__)
		st.tally["buy"] += 1
		if log is not None:
			log.append(("pioche " + c[1] if c[0] == "forge" else "%s %d" % (c[1], st.l(c[1])), spent / 60.0))
	raise RuntimeError("étage %d : trop d'achats" % f)


def target(eco, f):
	"""Durée visée de l'étage f (s) : TARGETS."""
	first, last, bend = TARGETS[eco.phase]
	return 60.0 * (first + (last - first) * (eco.mines.index(f) / (len(eco.mines) - 1)) ** bend)


AIMS = (0.0, 1.5, -1.5, -4.0)  # durées tentées à chaque étage, autour de la visée (min)
BEAMS = (3, 5, 8, 12)  # parties gardées d'un étage à l'autre : autant d'essais, le meilleur l'emporte
SLOT_GAIN = 0.13  # ce que la machine à sous doit ajouter au revenu, jouée à chaque recharge
SPREAD = (0.8, 0.88, 0.96, 1.04, 1.12, 1.2)  # allure des pénuries d'une partie à l'autre, le temps des étages en variant autant
SPIKE = 5.0  # un étage plus long que sa visée ne tire les suivants vers le haut que de tant (min)
DROP = 0.9  # recul toléré d'un étage à l'autre (min)
QUICK = 0.6  # un étage bouclé en moins que cette part de sa durée visée est expédié
BACK = 40.0  # ce que coûte un recul ou un étage expédié, face au même écart avec la durée visée
GROW = 1.08  # l'étage suivant coûte toujours au moins tant de plus
CHEAPEST = 10  # le premier
WORKERS = 2  # essais menés en même temps, dans chacune des trois phases
PASSES, STILL = 3, 0.08  # settle : essais au plus, et variation des ventes d'un étage en dessous de laquelle on s'arrête


def solve_prices(eco, st):
	"""Prix d'ascenseur de la phase en cours qui tiennent les durées visées, et mises de la machine à sous, toujours
	croissants : le meilleur des essais de BEAMS. Un premier passage donne le revenu de chaque étage, donc les mises. Rend
	(coût, prix, mises)."""
	bets = fair_bets(eco, smooth(eco, st, search_prices(eco, st, BEAMS[0]))[2])
	with multiprocessing.get_context("fork").Pool(WORKERS) as pool:  # les essais ne dépendent pas l'un de l'autre
		found = pool.starmap(attempt, [(eco, st, width, bets) for width in BEAMS])
	return min(found, key=lambda x: x[0]) + (bets,)


def attempt(eco, st, width, bets):
	"""Un essai de solve_prices : (coût, prix)."""
	return smooth(eco, st, search_prices(eco, st, width, bets))[:2]


def fair_bets(eco, run):
	"""Mise maximale de chaque étage de la phase jouée (run : smooth) : moyenne des mises justes à l'arrivée et au départ."""
	out = {}
	for f in eco.mines:
		if (eco.phase, f) >= eco.unlock_at("slot"):
			come, leave = run[f][0].clone(), run[f + 1][0].clone()
			come.top = leave.top = f
			out[str(f)] = nice(max([0.5 * (fair_bet(eco, come, f) + fair_bet(eco, leave, f))] + list(out.values())))
	return out


def misfit(t, goal, top):
	"""Ce que coûte un étage de t minutes, visé à goal, après des étages de top minutes au plus : écart au carré, recul et étage
	expédié punis en plus."""
	return (t - goal) ** 2 + BACK * (max(0.0, top - DROP - t) ** 2 + max(0.0, QUICK * goal - t) ** 2)


def above(price):
	"""Plus petit prix permis au-dessus d'un étage à ce prix."""
	up = nice(price * GROW)
	return up if up > price else nice(price + 10 ** max(0, math.floor(math.log10(max(price, 1))) - 1))


def rising(eco, prices, f):
	"""Prix rendus croissants autour de celui de l'étage f, gardé."""
	out, at = dict(prices), eco.mines.index(f)
	for a, b in zip(eco.mines[at:], eco.mines[at + 1:]):
		out[b] = max(out[b], above(out[a]))
	for a, b in reversed(list(zip(eco.mines[:at], eco.mines[1:at + 1]))):
		while out[a] > 0 and above(out[a]) > out[b]:
			out[a] = nice(min(out[b] / GROW, out[a] - 10 ** max(0, math.floor(math.log10(max(out[a], 1))) - 1)))
	return out


def search_prices(eco, st, width, bets=None):
	"""Prix, étage après étage. Un gros achat change d'étage au moindre changement de prix : on garde les width meilleures
	parties d'un étage à l'autre plutôt que de régler un étage puis le suivant. Mises : bets, sinon la juste à l'arrivée."""
	opened = eco.unlock_at("slot")
	beam = [(0.0, 0.0, 0.0, st.clone(), {}, dict(bets or {}))]  # coût, dernier prix, durée à tenir, partie, prix, mises
	for f in range(eco.d["floor_min"], eco.d["last_floor"] + 1):
		boss, nxt = eco.spec(f).get("boss"), []
		goal = 0.0 if boss else target(eco, f) / 60.0
		for cost, low, before, st, prices, stake in beam:
			eco.d["elevator_prices"], eco.d["slot_bets"] = dict(prices), dict(stake)
			st = st.clone()
			arrive(eco, st, f)
			if boss:
				play_floor(eco, st, f, 0)
				nxt.append((cost, low, before, st, prices, stake))
				continue
			if bets is None and (st.phase, f) >= opened:
				stake = dict(stake, **{str(f): nice(max([fair_bet(eco, st, f)] + list(stake.values())))})
				eco.d["slot_bets"] = stake
			for price, (t, s) in tries(eco, st, f, above(low), goal).items():
				nxt.append((cost + misfit(t, goal, before), price, min(max(before, t), goal + SPIKE), s, dict(prices, **{str(f): price}), stake))
		beam = sorted(nxt, key=lambda x: x[0])[:width]
	eco.d["slot_bets"] = beam[0][5]
	return {f: beam[0][4][str(f)] for f in eco.mines}


def smooth(eco, begin, prices):
	"""Dernière retouche des prix, sur la phase entière : tant qu'un étage dure moins qu'un étage d'en dessous (à DROP près), le
	sien monte ou celui d'en dessous baisse, si l'ensemble y gagne. Rend (coût, prix, partie)."""
	floors = list(range(eco.d["floor_min"], eco.d["last_floor"] + 1))

	def play(prices, kept, first):
		"""Rejoue à partir de l'étage first, avec les parties déjà gardées avant lui : {étage: (partie avant d'y arriver, minutes)}."""
		out = {f: kept[f] for f in floors if f < first}
		eco.d["elevator_prices"] = {str(f): p for f, p in prices.items()}
		st = (kept[first][0] if kept else begin).clone()
		for f in floors:
			if f >= first:
				before = st.clone()
				arrive(eco, st, f)
				out[f] = (before, play_floor(eco, st, f, prices.get(f, 0)) / 60.0)
		return out

	def judge(run):
		"""Coût, et reculs du pire au moindre : (minutes, étage trop court, étage trop long d'en dessous)."""
		cost, top, peak, backs = 0.0, 0.0, None, []
		for f in eco.mines:
			t = run[f][1]
			cost += misfit(t, target(eco, f) / 60.0, top)
			if top - t > DROP:
				backs.append((top - t, f, peak))
			if t > top:
				top, peak = t, f
		return cost, sorted(backs, reverse=True)

	best = play(prices, {}, floors[0])
	cost, backs = judge(best)
	tried, moving = set(), True
	while moving:
		moving = False
		for _, low, high in backs:
			found = None
			for f, k in [(low, k) for k in (1.05, 1.12, 1.25, 1.5)] + [(high, k) for k in (0.95, 0.88, 0.75)]:
				new = rising(eco, prices | {f: nice(prices[f] * k)}, f)
				if new == prices or tuple(new.values()) in tried or min(new.values()) < CHEAPEST:
					continue
				tried.add(tuple(new.values()))
				run = play(new, best, min(g for g in eco.mines if new[g] != prices[g]))
				c, b = judge(run)
				if c < (found[0] if found else cost - 0.05):
					found = (c, b, new, run)
			if found:
				cost, backs, prices, best = found
				moving = True
				break  # les reculs ont changé : on repart du pire
	return cost, {str(f): p for f, p in prices.items()}, best


def tries(eco, st, f, low, goal):
	"""Prix d'au moins low essayés à l'étage f : {prix: (minutes, partie à la sortie)}. Le moins cher d'abord, puis ceux qui
	comblent le temps qui manque, au revenu de la fin de l'étage."""
	out = {}

	def play(price):
		price = nice(max(low, price, CHEAPEST))
		if price not in out:
			s = st.clone()
			out[price] = (play_floor(eco, s, f, price, limit=240.0 * goal) / 60.0, s)
		return price

	first = play(low)
	for aim in AIMS:
		price = first
		for _ in range(2):
			t, s = out[price]
			price = play(price + (goal + aim - t) * rates(eco, s, f)[0] * 60.0)
	return out


def nice(x):  # deux chiffres significatifs
	step = 10 ** max(0, math.floor(math.log10(max(x, 1))) - 1)
	return int(round(x / step) * step)


def snapshot(eco, st, phase, f, floors, feats):
	"""Partie du joueur moyen à son arrivée sur l'étage f, pour la console (floor auto) : argent, pioche, améliorations,
	stockage, et son carnet (Journal) : paliers des missions globales réclamés avant lui (feats), totaux de la partie, chiffres
	des étages joués."""
	played = {k: d for k, d in floors.items() if k < (phase, f)}
	return {"money": max(0, int(st.money)), "pickaxe": st.tier, "upgrades": {k: v for k, v in sorted(st.lv.items()) if v > 0},
		"storage": {m: int(n) for m, n in sorted(st.store.items()) if int(n) > 0}, "feats": feats,
		"totals": {k: roundi(st.tally[k]) for k in NATURAL if st.tally[k] >= 0.5},
		"floors": {"%d:%d" % k: {"b": roundi(d["mined"] / nuggets(eco)), "s": roundi(d["sell"]), "m": roundi(d["earn"]), "t": roundi(d["time"])}
			for k, d in sorted(played.items()) if not d["boss"]}}


def _count(st, sold, mr, t, won):
	"""Ce que fait le joueur pendant t (--missions) : argent des ventes, pépites vendues et tirées, épreuves gagnées."""
	worth = sum(mr.values()) or 1.0
	st.tally["earn"] += sold
	st.tally["mined"] += worth * t
	st.tally["sell"] += max(0.0, sold) / max(1e-9, st.tally.get("_value", 1.0))
	st.tally["trial"] += won


def settle(eco, st):
	"""Prix d'ascenseur, mises et table « work » de la phase. Les missions paient autant que les ventes, qui dépendent de ce
	qu'elles paient : on recommence avec une table à mi-chemin de celle de la partie obtenue, jusqu'à ce qu'elle ne bouge presque
	plus. Gardés : la passe qui tient le mieux les durées, avec la table qui l'a réglée."""
	tried = []
	for k in range(PASSES):
		cost, eco.d["elevator_prices"], eco.d["slot_bets"] = solve_prices(eco, st)
		work = eco.d["work"]
		new = balance_missions.table(eco, play_floors(eco, st.clone(), eco.phase))
		moved = balance_missions.drift(eco, work, new)
		tried.append((cost, k, eco.d["elevator_prices"], eco.d["slot_bets"], balance_missions.blend(eco, work, new, 0.0)))
		print("phase %d, passe %d : écart aux durées visées %.0f, ventes d'un étage à %.0f %% de la table au plus" % (eco.phase, k + 1, cost, 100.0 * moved), flush=True)
		if moved < STILL:
			break
		eco.d["work"] = balance_missions.blend(eco, work, new, 0.5)
	_, _, eco.d["elevator_prices"], eco.d["slot_bets"], eco.d["work"] = min(tried, key=lambda x: x[:2])


def enter(eco, st, phase):
	"""Passage à la phase, depuis l'état st de la fin de celle d'avant."""
	if phase > 1:
		st.phase, st.top, st.idle, st.trips_phase, st.x, st.clock, st.mtrips = phase, -999, 0.0, st.trips, {}, 0.0, 0.0
		st.short = []
	eco.set_phase(phase)
	if eco.d.get("reset"):  # la progression repart de zéro (GameState._reset_progress)
		st.lv, st.tier, st.store, st.money = {}, 0, {}, 0.0


def play_phase(eco, st, phase, states=None, floors=None):
	"""Joue la phase depuis l'état st, modifié au passage ; une ligne par étage."""
	enter(eco, st, phase)
	return play_floors(eco, st, phase, states, floors)


def play_floors(eco, st, phase, states=None, floors=None):
	rows, floors = [], {} if floors is None else floors
	for f in range(eco.d["floor_min"], eco.d["last_floor"] + 1):
		boss, spec = bool(eco.spec(f).get("boss")), eco.spec(f)
		before, trips, sells, log, blocked, feats = dict(st.tally), st.trips, st.mtrips, [], set(), st.feats
		arrive(eco, st, f)
		if states is not None:
			states.setdefault(str(phase), {})[str(f)] = snapshot(eco, st, phase, f, floors, feats)
		inc0, slot0 = 0.0 if boss else rates(eco, st, f)[0] * 60.0, 0.0 if boss else slot_gain(eco, st, f)
		rush, burst = (0.0, 0.0) if boss else bests(eco, st, f)
		t = play_floor(eco, st, f, eco.price(f), log, blocked)
		row = {k: st.tally[k] - before[k] for k in st.tally if k[0] != "_"}
		row.update(phase=phase, floor=f, boss=int(boss), time=t, goal=0.0 if boss else target(eco, f), price=eco.price(f),
			pay=0.0 if boss else balance_missions.pay(eco, f), rush=rush, burst=burst,
			buys=log, buy=len(log), blocked=blocked, trips=st.trips - trips, sells=st.mtrips - sells, mk=st.mk, inc0=inc0,
			inc=0.0 if boss else rates(eco, st, f)[0] * 60.0, money=st.money, slot=0.0 if boss else 0.5 * ((slot0 or slot_gain(eco, st, f)) + slot_gain(eco, st, f)),
			grid=spec["grid"], tally=before)
		if not boss:
			mats = eco.d["materials"]
			worth = sum(q * mats[m]["value"] for m, q in eco.plans[f][2].items())
			row["bonus"] = balance_bonus.report(eco, st, f, lambda k: _flow(eco, st, f, k)[:2], target(eco, f), worth, _flow(eco, st, f)[3], row["mined"])
		floors[(phase, f)] = row
		rows.append(row)
	floors[(phase, 0)] = {"boss": 1, "tally": dict(st.tally)}
	if states is not None:
		states[str(phase)]["0"] = snapshot(eco, st, phase, 0, floors, st.feats)
	return rows


def slot_gain(eco, st, f):
	"""Ce que la machine à sous ajoute au revenu de l'étage f (part), temps passé devant compris, hors pénurie."""
	if st.l("slot") == 0:
		return 0.0
	game, bare = st.clone(), st.clone()
	game.mk = bare.mk = 1.0
	bare.lv["slot"] = 0
	return rates(eco, game, f)[0] / rates(eco, bare, f)[0] - 1.0


def show(rows, buys=False, bonus=False):
	"""Rapport d'une phase : une ligne par étage, puis le total ; « recul » : plus court qu'un étage d'en dessous."""
	money = lambda v: "{:,}".format(int(v)).replace(",", " ")
	top = 0.0
	for r in rows:
		t = r["time"] / 60.0
		notes = [] if r["boss"] else ["bourse ×%.2f" % r["mk"]] * (r["mk"] != 1.0)
		if r["trips"]:
			notes.append("%d redescentes pour des pépites" % r["trips"])
		if r["sells"] >= 0.05:
			notes.append("%.1f pour vendre" % r["sells"])
		if r["slot"]:
			notes.append("machine à sous %+.0f %%" % (100.0 * r["slot"]))
		if not r["boss"] and t < top - DROP:
			notes.append("RECUL de %.1f min" % (top - t))
		if not r["boss"]:
			top = max(top, t)
		print("P%d %3d  %12s  %5.1f min (visé %s)  %11s/min  %s" % (r["phase"], r["floor"], "boss" if r["boss"] else money(r["price"]), t,
			"-" if r["boss"] else "%.1f" % (r["goal"] / 60.0), "-" if r["boss"] else money(r["inc"]), ", ".join(notes)))
		if bonus and r.get("bonus"):
			print("        bonus toutes les %.0f min, revenu %+.1f %% ; stock gardé pour Bonne affaire : %+.0f %% du prix de l'étage" % (
				r["bonus"]["every"], 100.0 * r["bonus"]["gain"], 100.0 * r["bonus"]["abuse"]))
		if buys and r["buys"]:
			print("        " + ", ".join("%s (%.1f)" % b for b in r["buys"]))
		if buys and r["blocked"]:
			print("        bloqués faute de minerai : " + ", ".join(sorted("%s (%s)" % b for b in r["blocked"])))
	print("Phase %d : %.0f min dont boss %.0f, %d redescentes pour des pépites, %.1f pour vendre, argent gagné %s (missions : %s)" % (
		rows[0]["phase"], sum(r["time"] for r in rows) / 60, sum(r["time"] for r in rows if r["boss"]) / 60, sum(r["trips"] for r in rows),
		sum(r["sells"] for r in rows), money(sum(r["earn"] + r["gift"] for r in rows)), money(sum(r["gift"] for r in rows))))


def run(base, buys=False, states=None, floors=None, bonus=False):
	"""Les trois phases d'affilée ; renvoie l'état final."""
	eco, st = Eco(base), State()
	eco.follow = True
	for phase in range(1, 4):
		show(play_phase(eco, st, phase, states, floors), buys, bonus)
	print("Niveaux finaux : " + ", ".join("%s %d" % (k, v) for k, v in sorted(st.lv.items())) + ", pioche %d" % st.tier)
	return st


def solve(base):
	"""--solve : règle chaque phase (settle) ; la 1 d'abord, la 2 commence avec l'argent qu'elle laisse ; puis les deux autres en
	même temps, la 3 repart de zéro. Renvoie base avec ce que --write écrit (WRITTEN)."""
	base = copy.deepcopy(base)
	base["phases"]["1"].update(solve_phase(base, 1))
	ctx = multiprocessing.get_context("fork")
	out = ctx.Queue()
	jobs = [ctx.Process(target=lambda p=p: out.put((p, solve_phase(base, p)))) for p in (2, 3)]
	for j in jobs:
		j.start()
	for _ in jobs:
		p, found = out.get()
		base["phases"][str(p)].update(found)
	return base


def solve_phase(base, phase):
	eco, st = Eco(base), State()
	for p in range(1, phase):
		play_phase(eco, st, p)
	enter(eco, st, phase)
	settle(eco, st)
	return {what: eco.d[what] for what in WRITTEN if eco.d.get(what)}


def lazy(base, *skip):
	"""La même partie en ignorant des missions (« floor », « feats ») : minutes de chaque étage, {(phase, étage): minutes}."""
	eco, st, out = Eco(base), State(), {}
	eco.skip = set(skip)
	for phase in range(1, 4):
		for r in play_phase(eco, st, phase):
			out[(phase, r["floor"])] = r["time"] / 60.0
	return out


def lazy_runs(base):
	"""Toutes les missions, puis sans celles d'étage, puis sans aucune."""
	return [lazy(base), lazy(base, "floor"), lazy(base, "floor", "feats")]


def lazy_report(base):
	"""--lazy : durée de chaque phase selon les missions faites, et ce que devient un étage de mine (médiane, extrêmes)."""
	runs = lazy_runs(base)
	eco = Eco(base)
	print("            missions faites   sans celles d'étage             sans aucune")
	for p in range(1, 4):
		eco.set_phase(p)
		line = "Phase %d" % p
		for k, times in enumerate(runs):
			line += "%12.0f min" % sum(t for (q, _), t in times.items() if q == p)
			if k:
				more = sorted(times[(p, f)] / runs[0][(p, f)] for f in eco.mines if balance_missions.opened(eco, f))
				line += "  (×%.2f, de %.2f à %.2f)" % (more[len(more) // 2], more[0], more[-1])
		print(line)


WRITTEN = ("elevator_prices", "work", "slot_bets")


def write(base):
	"""Remplace les lignes WRITTEN de balance.json (phases.<n>) par celles de base, sans toucher au reste."""
	rows = BALANCE.read_text().split("\n")
	for what in WRITTEN:
		lines = [k for k, line in enumerate(rows) if re.match(r'\s*"%s": \{' % what, line)]
		found = [ph[what] for _, ph in sorted(base["phases"].items()) if ph.get(what)]
		assert len(lines) == len(found), what
		for k, values in zip(lines, found):
			rows[k] = re.sub(r"\{.*\}", lambda _: "{ " + ", ".join('"%s": %s' % (f, json.dumps(v)) for f, v in values.items()) + " }", rows[k])
	BALANCE.write_text("\n".join(rows))


if __name__ == "__main__":
	ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
	ap.add_argument("--solve", action="store_true", help="cherche les prix d'ascenseur des durées visées")
	ap.add_argument("--write", action="store_true", help="avec --solve : écrit les prix dans balance.json")
	ap.add_argument("--buys", action="store_true", help="détail des achats par étage")
	ap.add_argument("--states", action="store_true", help="écrit la partie du joueur moyen à chaque étage (floor auto)")
	ap.add_argument("--missions", action="store_true", help="paliers des missions globales, face à ce que fait le joueur moyen")
	ap.add_argument("--lazy", action="store_true", help="durées sans les missions d'étage, puis sans aucune")
	ap.add_argument("--bonus", action="store_true", help="fréquence et gain des bonus par étage")
	ap.add_argument("--recap", action="store_true", help="écrit docs/EQUILIBRAGE.md")
	a = ap.parse_args()
	states = {} if a.states else None
	floors = {} if a.missions or a.recap else None
	base = json.loads(BALANCE.read_text())
	if a.solve:
		base = solve(base)
	end = run(base, a.buys, states, floors, a.bonus)
	if a.missions:
		balance_missions.report(base, Eco, floors, end)
	if a.lazy:
		lazy_report(base)
	if a.solve and a.write:
		write(base)
		print("Prix, mises et table « work » écrits dans " + str(BALANCE))
	if a.recap:
		import balance_recap
		eco = Eco(json.loads(BALANCE.read_text()))
		played = {p: [r for (q, f), r in floors.items() if q == p and f] for p in range(1, 4)}

		def ores(p, f):
			eco.set_phase(p)
			return eco.plans[f][2]

		print("Récap écrit dans " + str(balance_recap.write(eco.base, played, ores, lazy_runs(eco.base))))
	if states is not None:
		body = ",\n".join('\t"%s": {\n%s\n\t}' % (p, ",\n".join('\t\t"%s": %s' % (f, json.dumps(s)) for f, s in fl.items()))
			for p, fl in states.items())
		STATES.write_text("{\n" + body + "\n}\n")
		print("Parties écrites dans " + str(STATES))
