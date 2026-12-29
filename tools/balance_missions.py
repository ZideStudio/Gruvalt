"""Missions (balance.json « missions ») dans la simulation d'équilibrage : ce que touche le joueur moyen, et quand.

- Missions d'étage (FloorMissions) : ensemble, « pay » fois les ventes de l'étage (table « work », FloorPay), versées en cours
  d'étage (TIMES), la prime avec la dernière.
- Missions globales (Feats) : « feats_pay » fois ce que paient celles de l'étage, à chaque étage. Chacun les finit à son
  rythme : payées au moment exact où cette partie-là les finit, elles feraient sauter les prix d'un étage à l'autre. --missions
  vérifie que leurs paliers rapportent bien cette moyenne : l'un est fini quand le compteur de la partie (State.tally) atteint son
  but ; un exploit, que le modèle ne compte pas, LATER étages après son ouverture, et par une part DONE des joueurs ; un bonus offert
  vaut les secondes de revenu qu'il fait gagner (balance_bonus.seconds), deux fois plus long.

La table « work » vient de la partie simulée elle-même (table) : `--solve` la refait avec les prix, jusqu'à ce qu'elle ne
bouge plus. eco.skip : ce que le joueur ignore (« floor », « feats » : `--lazy`)."""
import math

TIMES = (0.3, 0.4, 0.5, 0.6, 0.7)  # part de la durée visée de l'étage où chaque mission est finie : leurs buts en demandent ~55 %
LATER = 3  # exploits (adresse, chance, découverte) : étages de mine entre leur ouverture et leur réussite
DONE = 0.7  # et part des joueurs moyens qui les finissent
NEVER = ("trials_all",)  # trop long pour une ascension : jamais payé ici
ONLY = {"all_ores": (3, -6)}  # fini une fois la mithril et la pépite dorée revues
COLUMNS = {"min": 1, "clear": 1, "spin": 1}  # décimales de la table « work » ; les autres colonnes sont des comptes ronds
HOARD = 6  # vente chronométrée : le joueur met de côté au plus tant de fois ce qu'il vend d'habitude dans le même temps
CLIMB = 1.05  # les ventes d'un étage, dans la table, dépassent celles d'en dessous d'au moins autant
MOST = 0.67  # part de ce qui reste à faire dans la phase qu'un palier peut demander, au plus : deux boss sur trois
LONG = 0.8  # récompense d'un palier au long cours, prévu pour les prestiges : le seul à pouvoir dépasser la phase


def cfg(eco):
	return eco.base["missions"]


def opened(eco, f):
	return (eco.phase, f) >= eco.unlock_at("missions")


def work(eco, f, what):
	"""FloorPay.work : ce que le joueur moyen fait à l'étage f, d'après la table de la phase."""
	row = eco.d.get("work", {}).get(str(f))
	return row[cfg(eco)["work"].index(what)] if row and what in cfg(eco)["work"] else 0.0


def pay(eco, f):
	"""FloorPay.missions : ce que paient ensemble les missions de l'étage f."""
	return work(eco, f, "earn") * cfg(eco)["pay"] if opened(eco, f) else 0.0


def share(eco, f):
	"""FloorPay.share : part de l'argent d'un étage qui vient des ventes, pas des missions."""
	return 1.0 / (1.0 + cfg(eco)["pay"] * (1.0 + cfg(eco)["feats_pay"])) if opened(eco, f) else 1.0


def plan(eco, st, f, span, gift):
	"""Versements à venir sur l'étage f, prévu pour durer span secondes : st.due, [(instant, argent)]. gift(bonus) : argent que
	vaut un bonus offert. Les dictionnaires de st sont remplacés, jamais modifiés : ses copies les partagent."""
	due, total = [], pay(eco, f)
	if total > 0.0 and "floor" not in eco.skip:
		each = total * (1.0 - cfg(eco)["prime"]) / len(TIMES)
		due += [(x * span, each) for x in TIMES] + [(TIMES[-1] * span, total * cfg(eco)["prime"])]
	if total > 0.0 and "feats" not in eco.skip:
		due.append((0.5 * span, total * cfg(eco)["feats_pay"]))
		if eco.follow:
			st.feats, st.seen, st.claimed = dict(st.feats), dict(st.seen), dict(st.claimed)
			for fid, c in cfg(eco)["feats"].items():
				if not c.get("group"):  # groupe : le joueur moyen joue seul
					_steps(eco, st, f, fid, c, span, total, gift)
	st.due = sorted(due)


def _steps(eco, st, f, fid, c, span, total, gift):
	"""Paliers de la mission globale fid qui se finissent sur l'étage f ; le suivant ne s'ouvre qu'une fois celui d'avant réclamé."""
	while st.feats.get(fid, 0) < len(c["steps"]):
		k = st.feats.get(fid, 0)
		s = c["steps"][k]
		if (s[0], s[1]) > (st.phase, st.top) or "needs" in c and st.l(c["needs"]) == 0:
			break
		st.seen.setdefault((fid, k), (st.phase, f, st.tally["passed"]))
		if not _finished(eco, st, f, fid, c, k):
			break
		won = (s[3] + (gift(s[4]) / total if len(s) > 4 else 0.0)) * (1.0 if natural(eco, c) else DONE)
		st.feats[fid], st.claimed[(fid, k)] = k + 1, (st.phase, f, won)


def natural(eco, c):
	"""Série dont le modèle tient le compte."""
	return c.get("kind") in eco.counted


def _finished(eco, st, f, fid, c, k):
	"""Le palier k est fini sur l'étage f, où l'on arrive."""
	if fid in NEVER or fid in ONLY and (st.phase, f) < ONLY[fid]:
		return False
	if not natural(eco, c):
		return fid in ONLY or st.tally["passed"] - st.seen[(fid, k)][2] >= LATER
	return st.tally[c["kind"]] + work(eco, f, c["kind"]) >= c["steps"][k][2]


def table(eco, rows):
	"""Table « work » de la phase, d'après ses lignes jouées (play_phase) : ce que le joueur y fait dans la durée visée de
	l'étage, pas dans celle de cette partie-là. Les ventes montent d'étage en étage (climb), les récompenses avec. rush, burst : au
	mieux avec ses outils à l'arrivée (balance_sim.bests)."""
	mine = [r for r in rows if not r["boss"]]
	earn = climb([r["earn"] * r["goal"] / r["time"] for r in mine])
	out = {}
	for r, sold in zip(mine, earn):
		made = {c: r[c] * (1.0 if c == "buy" else r["goal"] / r["time"]) for c in cfg(eco)["work"] if c not in ("min", "earn", "rush", "burst")}
		usual = r["sell"] / r["time"] * cfg(eco)["goals"]["burst"]["time"]
		made.update(min=r["goal"] / 60.0, earn=sold, rush=r["rush"], burst=min(r["burst"], HOARD * usual))
		out[str(r["floor"])] = [round(made[c], COLUMNS[c]) if c in COLUMNS else int(round(made[c])) for c in cfg(eco)["work"]]
	return out


def climb(values):
	"""values au plus près, chacune au moins CLIMB fois celle d'avant : une pénurie tombée à un étage de la partie simulée ne doit pas
	y gonfler les récompenses. Étages qui reculent : ramenés ensemble à leur moyenne (régression isotone, en logarithmes)."""
	groups = []  # [somme, nombre]
	for i, v in enumerate(values):
		groups.append([math.log(max(v, 1.0)) - i * math.log(CLIMB), 1])
		while len(groups) > 1 and groups[-2][0] / groups[-2][1] > groups[-1][0] / groups[-1][1]:
			total, n = groups.pop()
			groups[-1][0] += total
			groups[-1][1] += n
	flat = [total / n for total, n in groups for _ in range(n)]
	return [math.exp(x + i * math.log(CLIMB)) for i, x in enumerate(flat)]


def drift(eco, old, new):
	"""Écart entre deux tables : la plus grande variation des ventes d'un étage."""
	k = cfg(eco)["work"].index("earn")
	return max(abs(new[f][k] / max(old.get(f, new[f])[k], 1.0) - 1.0) for f in new)


def blend(eco, old, new, part):
	"""La table new, ses ventes à la part « part » du chemin depuis celles de old (moyenne géométrique ; 0 : celles de old)."""
	k = cfg(eco)["work"].index("earn")
	return {f: r[:k] + [int(round(r[k] ** part * max(old.get(f, r)[k], 1.0) ** (1.0 - part)))] + r[k + 1:] for f, r in new.items()}


def report(base, make, floors, end):
	"""--missions : chaque palier des missions globales : ce qu'il reste à faire quand il s'ouvre, rapporté à ce que le joueur
	moyen fait d'ici la fin de la phase, l'étage où il le finit, et sa récompense en part des missions de cet étage. Puis le
	calendrier : combien s'ouvrent à chaque étage de mine."""
	num = lambda v: "{:,}".format(int(round(v))).replace(",", " ")
	eco, opens, bad = make(base), {}, []
	mines = {}
	for p in (1, 2, 3):
		eco.set_phase(p)
		mines[p] = [f for f in eco.mines if opened(eco, f)]
	order = [(p, f) for p in mines for f in mines[p]]
	print("\nmission        prévue     ouverte           but      à faire     part de la phase   finie       étages   part")
	for fid, c in base["missions"]["feats"].items():
		if c.get("group"):
			continue
		for k, s in enumerate(c["steps"]):
			seen, done = end.seen.get((fid, k)), end.claimed.get((fid, k))
			at = seen[:2] if seen else (s[0], s[1])
			opens.setdefault(at, []).append(fid)
			line = "%-11s%2d  P%d %4d  %-9s %11s" % (fid, k + 1, s[0], s[1], "P%d %d" % at if seen else "jamais", num(s[2]) if s[2] else "tout")
			long = s[3] >= LONG
			if natural(eco, c):
				left = s[2] - floors[at]["tally"][c["kind"]]
				rest = floors[(at[0], 0)]["tally"][c["kind"]] - floors[at]["tally"][c["kind"]]
				part = left / rest if rest > 0.0 else 9.99
				line += "  %11s  %12s" % (num(max(0.0, left)), "%.0f %%" % (100.0 * part))
				if part > MOST and not long:
					bad.append("%s %d : %.0f %% de la phase" % (fid, k + 1, 100.0 * part))
				if not done and not long:
					bad.append("%s %d : jamais finie" % (fid, k + 1))
				if left <= 0.0:
					bad.append("%s %d : déjà finie à l'ouverture" % (fid, k + 1))
			else:
				line += "  %11s  %12s" % ("-", "-")
			took = order.index(done[:2]) - order.index(at) if done and at in order and done[:2] in order else None
			print(line + "   %-10s %6s   %s%s" % ("P%d %d" % done[:2] if done else "-", "-" if took is None else took, "%.2f" % (done[2] if done else s[3]),
				"  bonus " + s[4] if len(s) > 4 else ""))
	print("\nOuvertures par étage : " + ", ".join("P%d %d : %d" % (p, f, len(opens.get((p, f), []))) for p, f in order))
	for p in mines:
		won = sum(d[2] for d in end.claimed.values() if d[0] == p)
		print("Phase %d : elles rapportent %.2f fois les missions d'un étage, en moyenne (prix réglés sur %.2f)" % (p, won / len(mines[p]), base["missions"]["feats_pay"]))
	empty = ["P%d %d" % o for o in order if o not in opens]
	print("Étages sans ouverture : " + (", ".join(empty) or "aucun"))
	print("À revoir : " + (" ; ".join(bad) or "rien"))
