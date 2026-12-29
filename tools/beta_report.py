"""Résumé des logs d'analyse (beta_logs.py), court exprès : ce qui sert à équilibrer (étages, achats, épreuves et boss face
au joueur simulé de balance_sim.py), puis la santé du jeu (beta_health.py). Une « partie » est une sauvegarde d'une
installation, suivie d'une session à l'autre ; un étage est « passé » quand le suivant est atteint, et son temps compte les
redescentes, comme dans la simulation."""
import json
from collections import Counter, defaultdict
from statistics import median

import balance_sim as sim
from beta_health import KEEP, bugs, clock, perf

SPENT = ("on", "afk", "menu", "bg")  # actif, parti (60 s sans geste), menu, arrière-plan
SKIP = 3  # étages au-dessus de celui du joueur simulé, à partir desquels un achat pas encore fait est « boudé »
FRAME = 7  # s : annonce et résultat d'une épreuve (RoomTrial.INTRO, OUTRO), comptés par la simulation, pas par les logs


class Run:
	"""Une partie : son étage le plus haut, le temps et les achats de chacun."""

	def __init__(self):
		self.top, self.first, self.over, self.on = None, None, False, 0.0
		self.spent = defaultdict(Counter)
		self.buys = []
		self.done = {}  # missions finies à chaque étage quitté, et combien il en avait

	def climb(self, at):
		if self.top is None:
			self.first = at
		if self.top is None or at > self.top:
			self.top = at


def num(v):
	return "{:,}".format(int(round(v))).replace(",", " ")


def pct(a, b):
	return "%d %%" % round(100 * a / b) if b else "-"


def place(at):
	return "P%d %d" % at


def nth(buys):
	"""[(phase, achat, étage)] -> [(phase, achat, combientième fois), étage] : la vitesse de frappe repart de zéro à chaque pioche."""
	seen = Counter()
	for phase, what, floor in buys:
		seen[(phase, what)] += 1
		yield (phase, what, seen[(phase, what)]), floor


def simulated():
	"""Joueur simulé : minutes par étage, étage de chaque achat (« swing 1 ») dans chaque phase ; nom des pioches, départ."""
	base = json.loads(sim.BALANCE.read_text())
	eco, st, time, buys = sim.Eco(base), sim.State(), {}, []
	for phase in (1, 2, 3):
		for r in sim.play_phase(eco, st, phase):
			time[(phase, r["floor"])] = r["time"] / 60
			buys += [(phase, what, r["floor"]) for what, _ in r["buys"]]
	return time, dict(nth(buys)), [p["name"] for p in base["pickaxes"]], (1, base["phases"]["1"]["floor_min"])


def follow(sessions):
	"""Parties reconstituées, dans l'ordre des sessions ; l'argent gagné, par source."""
	runs, money = {}, Counter()
	for s in sessions:
		run = None
		for r in s.rows["jeu"]:
			k = r.get("k")
			if k == "save":
				run = runs.setdefault((s.head.get("install"), r["run"]), Run())
			elif run is None:
				continue
			elif k == "floor":
				run.climb((r["p"], r["max"]))
			elif k == "state" and run.on == 0.0 and r.get("played", 0) > 90:
				run.first = None  # commencée avant les logs : son premier étage n'est pas entier
			elif k == "time":
				run.on += r.get("on", 0)
				for x in SPENT:
					run.spent[run.top][x] += r.get(x, 0)
			elif k == "buy":
				run.buys.append((run.top, r["id"], r["lvl"]))
			elif k == "floor_missions":
				run.done[tuple(int(x) for x in str(r["at"]).split(":"))] = (r["n"], r["of"])
			elif k == "end":
				run.over = True
			if k == "tally":
				money["ventes"] += r["n"].get("earn", 0)
			elif k == "mission":  # pépites reçues : comptées à leur vente
				money["missions globales" if r["feat"] else "missions d'étage"] += r["money"]
			elif k == "slot":
				money["machine à sous (net)"] += r["gain"] - r["bet"]
			elif k == "trial" and r["do"] == "end":
				money["épreuves gagnées" if r["stake"] > 0 else "épreuves perdues"] += r["stake"]
	return runs, money


def floors(runs, times):
	out = ["ÉTAGES (médianes en minutes ; actif : sans AFK, menu ni arrière-plan)",
		"            actif  (de - à)       total   AFK  simulé   écart  passé/atteint  finies  en sont là  missions d'étage"]
	for at in sorted({a for r in runs.values() for a in r.spent}):
		here = [r for r in runs.values() if at in r.spent]
		passed = [r for r in here if r.top > at]
		ended = [r for r in here if r.over and r.top == at]  # écran de fin de la démo ou de la bêta
		whole = [r for r in passed if r.first is not None or at > min(r.spent)]
		each = [r.spent[at]["on"] / 60 for r in whole]
		on = median(each) if each else None
		row = "  %-8s" % place(at)
		if on is None:
			row += "      -                     -     -"
		else:
			row += "  %5.1f  %-12s  %5.1f  %4.1f" % (on, "(%.1f - %.1f)" % (min(each), max(each)) if len(each) > 1 else "", median(sum(r.spent[at].values()) for r in whole) / 60, median(r.spent[at]["afk"] for r in whole) / 60)
		goal = times.get(at)
		row += "  %6s  %6s" % ("%.1f" % goal if goal else "-", "%+d %%" % round(100 * (on / goal - 1)) if goal and on else "-")
		stay = len(here) - len(passed) - len(ended)
		done = [r.done[at] for r in here if at in r.done]
		out.append((row + "  %13s  %6s  %10s  %16s" % ("%d/%d" % (len(passed), len(here)), len(ended) or "", stay or "",
			"%.1f/%d" % (sum(n for n, _ in done) / len(done), max(of for _, of in done)) if done else "")).rstrip())
	return out


def purchases(runs, plan, picks, start):
	"""Achats loin de l'étage prévu par la simulation (deux étages ou plus), qu'elle ne fait pas, ou que la moitié des
	joueurs passés SKIP étages plus haut n'ont toujours pas faits (parties suivies depuis le départ, start)."""
	at, done = defaultdict(list), {}
	for k, r in runs.items():
		done[k] = dict(nth((top[0], "pioche " + picks[lvl] if what == "pickaxe" and lvl < len(picks) else "%s %d" % (what, lvl), top[1])
			for top, what, lvl in r.buys))
		for what, floor in done[k].items():
			at[what].append(floor)
	early, late, extra, shunned = [], [], [], []
	for (p, name, n), goal in sorted(plan.items()):
		past = [k for k, r in runs.items() if r.first == start and r.top >= (p, goal + SKIP)]
		miss = [k for k in past if (p, name, n) not in done[k]]
		if past and len(miss) * 2 >= len(past):
			shunned.append("%s P%d (%d) %d/%d" % (name, p, goal, len(miss), len(past)))
	for (p, name, n), fs in sorted(at.items()):
		real, goal = round(median(fs)), plan.get((p, name, n))
		line = "%s P%d %d (%s) ×%d" % (name, p, real, goal if goal is not None else "jamais", len(fs))
		if goal is None:
			extra.append(line)
		elif abs(real - goal) >= 2:
			(early if real < goal else late).append(line)
	out = ["ACHATS : %d ; entre parenthèses, l'étage du joueur simulé" % sum(len(f) for f in at.values())]
	for title, rows in (("plus tôt", early), ("plus tard", late), ("jamais simulés", extra), ("boudés (joueurs sans / passés %d étages plus haut)" % SKIP, shunned)):
		if rows:
			out.append("  %s : %s%s" % (title, ", ".join(rows[:KEEP]), " … +%d" % (len(rows) - KEEP) if len(rows) > KEEP else ""))
	return out


def trials(sessions):
	stats, starts, ends, gaps = defaultdict(list), 0, 0, []
	for s in sessions:
		last = None
		for r in s.of("jeu", "trial"):
			if r["do"] == "start":
				starts += 1
				if not r["boss"]:
					if last is not None:
						gaps.append(r["t"] - last)
					last = r["t"]
				continue
			ends += 1
			stats[r["kind"]].append(r)
	if not stats:
		return []
	out = ["ÉPREUVES (prévu : joueur simulé ; durée : temps joué, sans l'annonce ni le résultat)",
		"               jouées  boss  gagnées  prévu  durée  prévu  niveau"]
	for k, rs in sorted(stats.items(), key=lambda x: -len(x[1])):
		guess = sim.TRIALS.get(k, (0, 0))
		out.append("  %-12s %6d %5d  %7s  %5s  %4d s  %3d s  %6.1f" % (k, len(rs), sum(r["boss"] for r in rs),
			pct(sum(r["won"] for r in rs), len(rs)), pct(guess[1], 1), median(r["s"] for r in rs), max(guess[0] - FRAME, 0),
			sum(r["lvl"] for r in rs) / len(rs)))
	rush = [r for rs in stats.values() for r in rs if r["rush"][1] > 0]
	out.append("  abandonnées %d ; en frénésie %d (gagnées %s) ; communes %d ; écart médian entre deux en salle %s" % (
		max(starts - ends, 0), len(rush), pct(sum(r["won"] for r in rush), len(rush)),
		sum(r["common"] for rs in stats.values() for r in rs), "%d s" % median(gaps) if gaps else "-"))
	return out


def bosses(sessions):
	stats, phase = defaultdict(list), 1
	for s in sessions:
		for r in s.rows["jeu"]:
			if r.get("k") == "floor":
				phase = r["p"]
			elif r.get("k") == "boss" and r["do"] == "end":
				stats[(phase, r["f"])].append(r)
	if not stats:
		return []
	out = ["BOSS", "            combats  gagnés  temps écoulé  fuis  durée  reste  ratées  essais avant victoire"]
	for at, rs in sorted(stats.items()):
		won = [r for r in rs if r["res"] == "won"]
		out.append("  %-8s  %7d  %6d  %12d  %4d  %3d s  %3s s  %6.1f  %s" % (place(at), len(rs), len(won),
			sum(r["res"] == "time" for r in rs), sum(r["res"] == "fled" for r in rs), median(r["s"] for r in rs),
			round(median(r["left"] for r in won)) if won else "-", sum(r["flops"] for r in rs) / len(rs),
			"%.1f" % (sum(r["try"] for r in won) / len(won)) if won else "-"))
	return out


def extras(sessions, money):
	"""Argent, bonus, machine à sous, refus de l'ascenseur, emploi du temps, pages."""
	out, did, tools, pages, refused = [], Counter(), Counter(), defaultdict(list), Counter()
	gifts, blocks, spins, top = defaultdict(list), Counter(), [], None
	for s in sessions:
		for r in s.rows["jeu"]:
			k = r.get("k")
			if k == "floor":
				top = (r["p"], r["max"])
			elif k == "time":
				did.update(r["do"])
				tools.update(r["tool"])
			elif k == "page":
				pages[r["id"]].append(r["s"])
			elif k == "refused":
				refused["%s au %s" % ({"INSUFFICIENT_FUNDS": "pas assez d'argent", "BOSS_FIRST": "boss d'abord"}.get(r["why"], "accès refusé"), place(top))] += 1
			elif k == "slot":
				spins.append(r)
			elif k == "bonus":
				blocks[r["do"]] += 1
				if r["do"] == "end":
					gifts[r["id"]].append(r["gain"])
	total = sum(v for v in money.values() if v > 0)
	if total:
		out.append("ARGENT gagné : " + ", ".join("%s %s (%s)" % (k, num(v), pct(v, total)) for k, v in money.most_common()))
	if spins:
		bet = sum(r["bet"] for r in spins)
		out.append("MACHINE À SOUS : %d tirages, %s rendus pour 100 misés" % (len(spins), round(100 * sum(r["gain"] for r in spins) / max(bet, 1))))
	if blocks:
		out.append("BONUS : %d blocs tombés, %d perdus ; gain médian : %s" % (blocks["block"], blocks["lost"],
			", ".join("%s %s ×%d" % (k, num(median(v)), len(v)) for k, v in sorted(gifts.items())) or "-"))
	if refused:
		out.append("ASCENSEUR refusé : " + ", ".join("%s ×%d" % x for x in refused.most_common(6)))
	if did:
		spent = sum(did.values())
		out.append("TEMPS ACTIF : " + ", ".join("%s %s" % (k, pct(v, spent)) for k, v in did.most_common()))
		out.append("OUTIL EN MAIN : " + ", ".join("%s %s" % (k, pct(v, sum(tools.values()))) for k, v in tools.most_common()))
	if pages:
		best = sorted(pages.items(), key=lambda x: -sum(x[1]))[:KEEP]
		out.append("PAGES (visites, temps total) : " + ", ".join("%s ×%d %s" % (k, len(v), "%d s" % sum(v)) for k, v in best))
	return out


def one(s):
	"""Une session en une ligne."""
	spent = Counter()
	for r in s.of("jeu", "time"):
		spent.update({x: r.get(x, 0) for x in SPENT})
	at = [place((r["p"], r["f"])) for r in s.of("jeu", "floor")] or ["-"]
	return "%s  %s %s  %s  %s dont actif %s  %s → %s  %d bugs%s%s" % (s.name, s.head.get("edition"), s.head.get("game"), s.head.get("install"),
		clock(s.length), clock(spent["on"]), at[0], at[-1], len(s.of("bugs", "bug")), "".join("  PLANTÉE" if r["how"] == "crash" else "  arrêt forcé" for r in s.of("bugs", "crash")[:1]),
		"  (console dev)" if s.dev else "")


def report(sessions, dev=False):
	fair = [s for s in sessions if dev or not s.dev]
	runs, money = follow(fair)
	times, plan, picks, start = simulated()
	games = Counter("%s %s" % (s.head.get("edition"), s.head.get("game")) for s in sessions)
	spent = sum((r.spent[a] for r in runs.values() for a in r.spent), Counter())
	out = ["LOGS GRUVALT : %d installation(s), %d session(s), %d partie(s) ; %s" % (len({s.head.get("install") for s in sessions}), len(sessions),
		len(runs), ", ".join("%s ×%d" % g for g in games.items())),
		"Temps de jeu %s, dont actif %s, AFK %s" % (clock(sum(spent.values())), clock(spent["on"]), clock(spent["afk"]))]
	if sum(s.lost for s in sessions):
		out.append("%d ligne(s) illisible(s) écartée(s)" % sum(s.lost for s in sessions))
	if len(fair) < len(sessions):
		out.append("%d session(s) faussée(s) par la console dev : hors équilibrage, comptées dans les bugs et la perf (--dev pour les inclure)" % (len(sessions) - len(fair)))
	parts = [floors(runs, times) + purchases(runs, plan, picks, start)] if runs else []
	parts += [trials(fair), bosses(fair), extras(fair, money), bugs(sessions), perf(sessions)]
	return "\n\n".join(["\n".join(out)] + ["\n".join(p) for p in parts if p])
