class_name Shaft
extends RefCounted
## Géométrie verticale de la mine : hauteur du sol de chaque étage dans la gaine de l'ascenseur. Les étages sont
## espacés d'Elevator.SPACING ; au-dessus d'un étage de boss, l'étage de maintenance est Maintenance.BOSS_SCALE
## fois plus haut (il a livré le boss), ce qui décale tous les étages suivants.

const BOSS_EXTRA := (MineFloor.ROOF - MineFloor.HEIGHT) * (Maintenance.BOSS_SCALE - 1.0)
## Durée d'un étage à la vitesse 1 (s), et ce qu'un étage de boss y ajoute : le temps de trajet ne dépend pas des hauteurs.
const PACE := 16.0
const BOSS_PACE := 3.5


## Hauteur du sol de l'étage f.
static func floor_y(f: int) -> float:
	var y := Economy.idx(f) * Elevator.SPACING
	for b in Economy.boss_floors():
		if b < f:
			y += BOSS_EXTRA
	return y


## Distance du sol de l'étage f à celui du suivant.
static func gap(f: int) -> float:
	return floor_y(f + 1) - floor_y(f)


## Durée du trajet de l'étage a à l'étage b, à la vitesse 1 (s).
static func trip(a: int, b: int) -> float:
	var out := 0.0
	for f in range(mini(a, b), maxi(a, b)):
		out += PACE + (BOSS_PACE if Economy.is_boss(f) else 0.0)
	return out


## Haut de l'étage de maintenance de l'étage f, en coordonnées de l'étage : le même à toutes les phases, qu'il soit
## noir (Maintenance) ou qu'on y voie la salle de monitoring (ControlRoom).
static func roof(f: int) -> float:
	return MineFloor.ROOF + (BOSS_EXTRA if Economy.is_boss(f) else 0.0)


## Étage dont le sol est le plus proche de la hauteur y (le 0, la surface, compris).
static func floor_at(y: float) -> int:
	var best := int(Economy.data.floor_min)
	for f in range(best, int(Economy.data.last_floor) + 2):
		if absf(floor_y(f) - y) < absf(floor_y(best) - y):
			best = f
	return best
