"""Récap d'équilibrage (docs/EQUILIBRAGE.md), écrit par `balance_sim.py --recap` depuis la partie simulée du joueur moyen :
durées par phase et par étage, déblocages, machine à sous, missions globales. Jamais corrigé à la main."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RECAP = ROOT / "docs" / "EQUILIBRAGE.md"
TEXTS = json.loads((ROOT / "data" / "lang" / "fr.json").read_text())
ROMAN = ("I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX")


def num(v):
	return "{:,}".format(int(round(v))).replace(",", " ")


def short(v):  # montants lisibles d'un coup d'œil : 12,3K, 1,2M
	for size, unit in ((1e9, "B"), (1e6, "M"), (1e4, "K")):
		if v >= size:
			size = 1e3 if unit == "K" else size
			return ("%.3g" % (v / size)).replace(".", ",") + unit
	return num(v)


def clock(minutes):
	h, m = divmod(int(round(minutes)), 60)
	return "%d h %02d" % (h, m) if h else "%d min" % m


def dec(v):
	return ("%.1f" % v).replace(".", ",")


def name(base, item):
	"""Nom français d'un achat du journal : « bucket 1 », « pioche COPPER »."""
	first, last = item.rsplit(" ", 1)
	if first == "pioche":
		return "pioche " + TEXTS[last].lower()
	text = TEXTS[base["upgrades"][first]["name"]]
	if first.startswith("ar_") and first != "ar_glasses":
		text = "Lunettes RA : " + text.lower()
	return text[0].upper() + text[1:].lower() if text.isupper() else text


def table(head, rows):
	yield "| " + " | ".join(head) + " |"
	yield "|" + "---|" * len(head)
	for r in rows:
		yield "| " + " | ".join(str(c) for c in r) + " |"


def trips(r):
	"""Redescentes du joueur moyen depuis l'étage : aller-retour pour des pépites, chance qu'une pénurie l'y envoie."""
	out = ["%d pour des pépites" % r["trips"]] if r["trips"] else []
	return ", ".join(out + (["pénurie %d %%" % round(100 * r["sells"])] if r["sells"] >= 0.05 else []))


def opening(base, c, step):
	"""(phase, étage) où un palier s'ouvre : le sien, ou celui de l'outil que la mission attend (needs) s'il vient plus tard."""
	at = tuple(step[:2])
	if "needs" not in c:
		return at
	tool = base["phases"][str(at[0])].get("unlocks", {}).get(c["needs"], base["unlocks"][c["needs"]])
	return max(at, tuple(tool) if isinstance(tool, list) else (1, tool))


def feat(base, fid, k):
	"""Un palier, comme le terminal le dit : « Mineur II : casse 750 blocs », et le bonus qu'il offre."""
	m = base["missions"]
	c = m["feats"][fid]
	step = c["steps"][k]
	text = TEXTS.get("FEAT_%s_DESC" % fid.upper()) or TEXTS["MISSION_" + c["kind"].upper()]
	for key, v in (("{n}", num(step[2])), ("{m}", str(m["trick_range"])), ("{s}", str(m["goals"].get(fid, {}).get("time", ""))), (" {bill}", "")):
		text = text.replace(key, v)
	title = TEXTS["FEAT_" + fid.upper()] + (" " + ROMAN[k] if len(c["steps"]) > 1 else "")
	gift = " (+ %s ×%d)" % (TEXTS["BONUS_" + step[4].upper()], m["bonus_time"]) if len(step) > 4 else ""
	return title + " : " + text.lower().replace("roombot", "Roombot") + gift


def opened(base, phase, floors):
	"""Paliers des missions globales ouverts à chaque étage de la phase."""
	out = {}
	for fid, c in base["missions"]["feats"].items():
		for k, step in enumerate(c["steps"]):
			at = opening(base, c, step)
			if at[0] == phase and not c.get("group"):
				out.setdefault(max([f for f in floors if f <= at[1]] or floors[:1]), []).append(feat(base, fid, k))
	return out


def build(base, played, ores, skipped):
	"""played : lignes de play_phase par phase ; ores(phase, étage) : part de chaque minerai ; skipped : balance_sim.lazy_runs."""
	yield "# Équilibrage"
	yield ""
	yield "Écrit par `python3 tools/balance_sim.py --recap` : **ne pas corriger à la main**, les réglages sont dans `data/balance.json`."
	yield "Durées d'un joueur moyen simulé, qui n'a pas encore été comparé à de vraies parties (`PLAYER`, `tools/balance_sim.py`)."
	yield ""
	yield "## Les trois phases"
	yield ""
	rows = []
	for p, floors in played.items():
		mine = [r for r in floors if not r["boss"]]
		times = [r["time"] / 60 for r in mine]
		rows.append(["Phase %d" % p, clock(sum(r["time"] for r in floors) / 60), clock(sum(r["time"] for r in floors if r["boss"]) / 60),
			"%s → %s min" % (dec(times[0]), dec(times[-1])), short(sum(r["earn"] + r["gift"] for r in floors)), short(sum(r["gift"] for r in floors)),
			sum(r["trips"] for r in floors), dec(sum(r["sells"] for r in floors))])
	yield from table(["", "Durée", "dont boss", "Du premier au dernier étage", "Argent gagné", "dont missions", "Redescentes pour des pépites", "Pénuries qui font redescendre"], rows)
	yield ""
	yield "## Sans les missions"
	yield ""
	yield "La même partie, sans réclamer les missions d'étage, puis sans aucune. Entre parenthèses : ce que devient un étage de mine, en médiane, dès"
	yield "l'ouverture des missions."
	yield ""
	rows = []
	for p, floors in played.items():
		line = ["Phase %d" % p]
		for k, times in enumerate(skipped):
			more = sorted(times[(p, r["floor"])] / skipped[0][(p, r["floor"])] for r in floors if not r["boss"] and r["pay"] > 0.0)
			line.append(clock(sum(t for (q, _), t in times.items() if q == p)) + (" (×%s)" % ("%.1f" % more[len(more) // 2]).replace(".", ",") if k else ""))
		rows.append(line)
	yield from table(["", "Missions faites", "Sans celles d'étage", "Sans aucune"], rows)
	yield ""
	yield "## Déblocages"
	yield ""
	yield "Étage où l'amélioration s'ouvre, puis moment où le joueur moyen l'achète (temps depuis le début de la phase, boss compris)."
	yield ""
	bought, order = {}, []
	for p, floors in played.items():
		t = 0.0
		for r in floors:
			at = t
			for item, spent in r["buys"]:
				at += spent
				what, level = item.rsplit(" ", 1)
				key = item if what == "pioche" else what
				if key not in order:
					order.append(key)
				if (3 if p == 3 else 1, key) not in bought:
					bought[(3 if p == 3 else 1, key)] = (p, r["floor"], at)
			t += r["time"] / 60
	rows = []
	for key in order:
		line = [name(base, key if key.startswith("pioche") else key + " 1")]
		for part in (1, 3):
			hit = bought.get((part, key))
			line.append("phase %d, %d : %s" % (hit[0], hit[1], clock(hit[2])) if hit else "-")
		rows.append(line)
	yield from table(["", "Phases 1 et 2", "Phase 3"], rows)
	for p, floors in played.items():
		yield ""
		yield "## Phase %d, étage par étage" % p
		yield ""
		yield "Redescentes : « pénurie 40 % » : sur 100 parties, 40 ont une pénurie qui fait redescendre vendre depuis cet étage."
		yield ""
		feats = opened(base, p, [r["floor"] for r in floors])
		rows = []
		for r in floors:
			f = r["floor"]
			if r["boss"]:
				rows.append(["**%d**" % f, dec(r["time"] / 60), "boss", "", "", "", "", "", "<br>".join(feats.get(f, []))])
				continue
			first = [name(base, b) for b, _ in r["buys"] if b.startswith("pioche") or b.endswith(" 1")]
			more = len(r["buys"]) - len(first)
			buys = ", ".join(first) + (" + " if first and more else "") + ("%d niveau%s" % (more, "x" if more > 1 else "") if more else "")
			mix = ", ".join("%s %d %%" % (TEXTS[m.upper()].lower(), round(100 * k)) for m, k in sorted(ores(p, f).items(), key=lambda x: -x[1]) if k >= 0.01)
			rows.append([f, dec(r["time"] / 60), short(r["price"]), short(r["pay"]) if r["pay"] else "-", short(r["inc"]), mix, buys, trips(r), "<br>".join(feats.get(f, []))])
		yield from table(["Étage", "Durée (min)", "Ascenseur", "Missions d'étage", "Ventes / min", "Minerais", "Achats du joueur moyen", "Redescentes", "Missions globales qui s'ouvrent"], rows)
	yield ""
	yield "## Machine à sous"
	yield ""
	yield "Mise maximale par lancer, selon l'étage le plus haut atteint, et ce que la machine ajoute au revenu quand on y joue à chaque recharge."
	yield ""
	rows = []
	for p, floors in played.items():
		bets = base["phases"][str(p)].get("slot_bets", {})
		for r in floors:
			if str(r["floor"]) in bets:
				rows.append(["phase %d, %d" % (p, r["floor"]), short(bets[str(r["floor"])]), "%+.0f %%" % (100 * r["slot"])])
	yield from table(["Étage", "Mise maximale", "Gain net"], rows)
	yield ""
	yield "## Bonus"
	yield ""
	yield "Tirage à chaque dalle ; le premier, garanti, n'est pas compté. Dernière colonne : le plus que rapporte une Bonne affaire à qui a gardé"
	yield "au stockage les pépites de l'étage entier, vendues à l'aspistolet pendant sa durée."
	yield ""
	rows = []
	for p, floors in played.items():
		seen = [r["bonus"] for r in floors if r.get("bonus")]
		if seen:
			rows.append(["Phase %d" % p, "%d min" % round(len(seen) / sum(1.0 / b["every"] for b in seen)),
				"%+.1f %%" % (100 * sum(b["gain"] for b in seen) / len(seen)), "%d %% du prix de l'étage" % round(100 * max(b["abuse"] for b in seen))])
	yield from table(["", "Un bonus toutes les", "Revenu en plus", "Vente gardée, au plus"], rows)


def write(base, played, ores, skipped):
	RECAP.write_text("\n".join(build(base, played, ores, skipped)) + "\n")
	return RECAP
