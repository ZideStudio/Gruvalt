"""Santé du jeu, d'après les logs d'analyse (beta_logs.py) : erreurs et plantages, puis performances par machine et par
situation. Compte toutes les sessions, même celles où la console dev a servi."""
from collections import defaultdict
from statistics import median

KEEP = 12  # lignes gardées d'une liste
SLOW = 45  # images par seconde en dessous desquelles une machine rame
LEAK = 5000  # nœuds de plus en une session : fuite probable


def clock(s):
	h, m = divmod(int(round(s / 60)), 60)
	return "%d h %02d" % (h, m) if h else "%d min" % m


def bugs(sessions):
	seen, crashes = {}, []
	for s in sessions:
		again = {}
		for r in s.of("bugs", "again"):
			again.update(r["n"])
		for r in s.of("bugs", "bug"):
			key = (r["type"], r["at"], (r["stack"] or [""])[0])
			b = seen.setdefault(key, {"n": 0, "who": set(), "row": r})
			b["n"] += again.get(str(r["id"]), 1)
			b["who"].add(s.name)
		for r in s.of("bugs", "crash"):
			crashes.append((s, r))
	out = ["BUGS : %d différents, %d plantages, %d arrêts forcés" % (len(seen), sum(r["how"] == "crash" for _, r in crashes),
		sum(r["how"] != "crash" for _, r in crashes))]
	for (kind, at, _), b in sorted(seen.items(), key=lambda x: (x[0][0] == "warning", -len(x[1]["who"]), -x[1]["n"]))[:KEEP]:
		out.append("  [%s] ×%d, %d session(s), à %s : %s" % (kind, b["n"], len(b["who"]), b["row"]["place"], b["row"]["text"].split("\n")[0][:160]))
		out.append("      " + " < ".join([at] + [f for f in b["row"]["stack"] if f != at][:4])[:300])
	for s, r in crashes[:KEEP]:
		tail = [x.strip() for x in r["tail"].split("\n") if x.strip()]
		start = next((i for i, x in enumerate(tail) if "crash" in x.lower()), max(len(tail) - 6, 0))
		out.append("  %s : %s à %s, après %s" % ("PLANTAGE" if r["how"] == "crash" else "arrêt forcé", s.name, r["at"] or "?", clock(r["t"])))
		out += ["      " + x[:200] for x in tail[max(start - 2, 0):start + 8]] if r["how"] == "crash" else []
	return out


def perf(sessions):
	"""Images par seconde par machine, puis par situation, en jeu seulement ; les à-coups."""
	pcs, known, spots, hitches, gaps, hours = {}, {}, defaultdict(list), defaultdict(list), [], 0.0
	for s in sessions:
		cols = (s.of("perf", "cols") or [{"cols": []}])[0]["cols"]
		rows = [dict(zip(cols, r)) for r in s.rows["perf"] if isinstance(r, list) and len(r) == len(cols)]
		rows = [r for r in rows if " menu" not in str(r["place"])]  # image ralentie exprès au menu (MenuIdle)
		who = s.head.get("install")
		pc = known[who] = (s.of("perf", "machine") or [known.get(who, {})])[0]  # session trop courte : celle d'avant
		if rows:
			pcs.setdefault((who, pc.get("gpu") or pc.get("cpu")), []).append((s, pc, rows))
			hours += s.length / 3600
		for r in rows:
			spots[" ".join(x.split(":")[0].split("/")[0] for x in str(r["place"]).split(" ")[1:]) or "-"].append(r)
		for r in s.of("perf", "hitch"):
			hitches[r["at"].split(" ", 1)[-1]].append(r["ms"])
		gaps += [r["s"] for r in s.of("perf", "gap")]
	if not pcs:
		return []
	out = ["PERF par machine (fps médian, 5 % les plus bas, pire image ; processeur, carte graphique)"]
	for (_, name), all_ in pcs.items():
		rows, (s, pc, last) = [r for x in all_ for r in x[2]], all_[-1]
		fps, sets = sorted(r["fps"] for r in rows), {}
		for x in s.of("jeu", "settings"):
			sets.update(x)
		mid = median(fps)
		out.append("  %s · %s · %s %s · graphismes %s, limite %s : %d fps, %d, %d ms ; %.1f ms, %s ; vidéo %d Mo%s" % (name or "?", pc.get("cpu", "?"),
			pc.get("os", "?"), pc.get("render", ""), sets.get("graphics", "?"), sets.get("max_fps") or "aucune", mid, fps[len(fps) // 20], max(r["worst"] for r in rows),
			median(r["cpu"] for r in rows), "%.1f ms" % median(r["gpu"] for r in rows) if any(r["gpu"] for r in rows) else "non mesurée",
			max(r["vram"] for r in rows), "  ← RAME" if mid < SLOW else ""))
		grown = last[-1]["nodes"] - last[len(last) // 10]["nodes"]
		if grown > LEAK:
			out.append("      nœuds : +%d pendant la dernière session (fuite ?)" % grown)
	out.append("PERF par situation (fps médian, 5 % les plus bas, pire image, dessins, pépites)")
	for k, rows in sorted(spots.items(), key=lambda x: median(r["fps"] for r in x[1]))[:KEEP]:
		fps = sorted(r["fps"] for r in rows)
		out.append("  %-18s %3d  %3d  %4d ms  %5d  %4d" % (k, median(fps), fps[len(fps) // 20], max(r["worst"] for r in rows),
			median(r["draws"] for r in rows), max(r["nuggets"] for r in rows)))
	if hitches:
		n = sum(len(v) for v in hitches.values())
		out.append("À-COUPS de plus de 100 ms : %d (%.0f par heure) ; %s" % (n, n / max(hours, 0.01), ", ".join(
			"%s ×%d (%d ms)" % (k, len(v), max(v)) for k, v in sorted(hitches.items(), key=lambda x: -len(x[1]))[:6])))
	if gaps:
		out.append("GELS de plus de 10 s, ou mises en veille : %d (le plus long : %d s)" % (len(gaps), max(gaps)))
	return out
