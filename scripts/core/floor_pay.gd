class_name FloorPay
extends RefCounted
## Argent d'un étage d'après ce qu'un joueur moyen y fait : la table « work » de chaque phase, écrite par balance_sim.py
## avec les prix d'ascenseur (colonnes : missions.work). Les missions d'étage paient autant que les ventes, et le prix de
## l'ascenseur en tient compte ; ce qui ne doit pas grossir avec elles (épreuves, boss raté) se mesure à la part des ventes
## (share, sales).


## Ce qu'un joueur moyen fait à l'étage f de la phase en cours : minutes (« min »), blocs (« break »), pépites (« sell »),
## argent des ventes (« earn »)…
static func work(f: int, what: String) -> float:
	var row: Array = Economy.data.work.get(str(f), [])
	var k: int = Economy.base.missions.work.find(what)
	return float(row[k]) if k >= 0 and k < row.size() else 0.0


## Ce que paient ensemble les missions de l'étage f ; rien avant leur ouverture.
static func missions(f: int) -> float:
	var at := Economy.unlock_at("missions")
	if Economy.phase < at[0] or (Economy.phase == at[0] and f < at[1]):
		return 0.0
	return work(f, "earn") * float(Economy.base.missions.pay)


## Part de l'argent de l'étage f qui vient des ventes, pas des missions (d'étage, et globales : « feats_pay » de celles-là).
static func share(f: int) -> float:
	var c: Dictionary = Economy.base.missions
	return 1.0 / (1.0 + float(c.pay) * (1.0 + float(c.feats_pay))) if missions(f) > 0.0 else 1.0


## Ce que les ventes paient du prix de l'ascenseur de l'étage f.
static func sales(f: int) -> float:
	return Economy.elevator_price(f) * share(f)


## Montant d'une récompense, en compte rond (à l'unité sous 100 : Economy.round_down y va à la dizaine).
static func round_pay(v: float) -> float:
	return maxf(floorf(v), 1.0) if v < 100.0 else Economy.round_down(v)
