"""Bonus (balance.json « bonuses », Bonuses) dans la simulation d'équilibrage : ce qu'ils ajoutent en moyenne au revenu d'un
étage. Fréquence : tirage à chaque dalle (une toute neuve à l'arrivée sur un étage) selon le temps écoulé depuis le dernier ; effet : le même calcul de revenu
(balance_sim._flow) refait avec le bonus, pendant sa durée. Le premier, garanti, n'est pas compté : il ne vaut que 30 s."""


def kinds(eco, st, f):
	"""Bonus tirables à l'étage f (Bonuses._ready_for)."""
	b = eco.base["bonuses"]
	if (st.phase, st.top) < tuple(b["frenzy"]["at"]) or eco.spec(f).get("boss"):
		return ()
	out = [k for k in b if isinstance(b[k], dict) and (st.phase, st.top) >= tuple(b[k]["at"])]
	return tuple(k for k in out if (k != "vacuum" or st.l("vacuum") > 0) and (k != "vein" or rarest(eco, f) >= 1.15))


def rarest(eco, f):
	"""Valeur du minerai le plus précieux de l'étage, rapportée à la moyenne (BonusVein.best)."""
	mats, ores = eco.d["materials"], eco.plans[f][2]
	mean = sum(q * mats[m]["value"] for m, q in ores.items())
	return max(mats[m]["value"] for m in ores) / mean


def interval(eco, slab, stay):
	"""Temps moyen (s) de la fin d'un bonus au bloc suivant, une dalle durant slab secondes et un étage stay."""
	slab = stay / (stay // slab + 1.0)  # la dernière dalle d'un étage est rarement finie : la suivante arrive plus tôt
	left, t, mean = 1.0, 0.0, 0.0
	while left > 0.001:
		t += slab
		p = [q for at, q in eco.base["bonuses"]["chances"] if t >= at][-1]
		mean += left * p * t
		left *= 1.0 - p
	return mean + slab / 2.0  # le bloc est cassé, en moyenne, au milieu de la dalle


def seconds(eco, k, flow):
	"""Secondes de revenu que fait gagner un bonus k : en pépites, puis en argent."""
	b = eco.base["bonuses"][k]
	if k == "sale":
		return 0.0, b["time"] * (b["power"] - 1.0)
	base, slab = flow("")
	if k == "vein":
		return 0.0, b["share"] * slab
	more = b["time"] * (flow(k)[0] / base - 1.0)
	return more, more


def gain(eco, st, f, flow, stay):
	"""Part ajoutée aux pépites, puis à l'argent ; flow(bonus) : pépites par seconde et durée d'une dalle avec lui."""
	pool, b = kinds(eco, st, f), eco.base["bonuses"]
	if not pool:
		return 0.0, 0.0
	slab = flow("")[1]
	total = float(sum(b[k]["weight"] for k in pool))
	nug = cash = last = 0.0  # secondes de revenu gagnées, durée, par bonus tiré
	for k in pool:
		w = b[k]["weight"] / total
		more, sold = seconds(eco, k, flow)
		nug += w * more
		cash += w * sold
		last += w * b[k].get("time", slab)
	every = interval(eco, slab, stay) + last
	return nug / every, cash / every


def report(eco, st, f, flow, stay, worth, trip, floor):
	"""Pour --bonus et le récap : fréquence (min), gain moyen, et l'abus du stockage : pépites gardées, vendues d'un trait pendant une
	Bonne affaire (trip : pépites par voyage et sa durée), au plus celles de l'étage entier (floor), face au prix de l'étage."""
	pool = kinds(eco, st, f)
	if not pool:
		return None
	_, slab = flow("")
	b = eco.base["bonuses"]["sale"]
	sold = min(floor, trip[0] / trip[1] * b["time"])
	extra = sold * worth * (b["power"] - 1.0)
	return {"every": interval(eco, slab, stay) / 60.0, "gain": gain(eco, st, f, flow, stay)[1], "abuse": extra / max(eco.price(f), 1.0)}
