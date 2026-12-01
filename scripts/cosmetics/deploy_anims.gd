class_name DeployAnims
extends RefCounted
## Animations de déploiement des outils (Cosmetics, listes « <outil>_deploy ») : pose de l'outil à l'avancement k (0
## rangé, 1 en main) : décalage dans la vue (m), rotation (rad), échelle (Vector3, dans les axes de la vue), visible ou
## non, et ce que jouent les effets de la main (ToolDeploy : bits, voxels, echo). Jouée par la main et sur sa carte
## (DeployArt). Même durée pour toutes (balance : tool_swap) : un cosmétique ne change pas la partie.
## - Levée (rise, d'origine) : de bas en haut, penché.
## - Moulinet (flourish, gagné au boss du -20 de la phase 2) : un tour autour de la main en montant.
## - Double salto (flip, DLC) : un tour et demi sur l'axe x autour de son milieu (center), parti tête en bas.
## - Téléportation (teleport, DLC) : des cubes aux couleurs de l'outil convergent sur sa forme, puis il apparaît.
## - Écho (echo, DLC) : trois copies translucides arrivent en décalé et se fondent en lui.
## - Pixelisation (pixelate, DLC) : en gros pixels, puis en moyens, puis net, trois paliers égaux (ToolBits.voxels).
## - Surtension (surge, DLC) : glisse du bord droit en grésillant comme un tube qu'on allume, l'aura (ToolAura)
##   flamboie quand il prend (STRIKE) puis reste douce.
## Rangé : la Levée à l'envers pour les animations de mouvement (SIMPLE), les autres jouées à l'envers.

const STRIKE := 0.55  # Surtension : avancement où le tube prend, l'aura flamboie
const FLICKER := [0.08, 0.14, 0.2, 0.29, 0.35, 0.46]  # bascules allumé / éteint avant STRIKE
const APPEAR := 0.6  # Téléportation : l'outil apparaît, ses cubes s'effacent
const MERGE := 0.75  # Écho : les copies se fondent dans l'outil
const STEPS := [1.0 / 3.0, 2.0 / 3.0]  # Pixelisation : fin des gros pixels, puis des moyens
const SIMPLE := ["flourish", "flip"]


static func pose(id: String, k: float, lowering := false) -> Dictionary:
	k = clampf(k, 0.0, 1.0)
	if lowering and id in SIMPLE:
		id = "rise"
	var out := pow(1.0 - k, 3.0)  # reste du chemin, qui ralentit à l'arrivée
	var q := {"pos": Vector3.ZERO, "rot": Vector3.ZERO, "scale": Vector3.ONE, "shown": k > 0.0}
	match id:
		"flourish":
			var c1 := 1.70158  # léger dépassement de taille avant de se poser
			var grow := 1.0 + (c1 + 1.0) * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)
			q.pos = Vector3(0.12, -0.3, 0.02) * out
			q.rot = Vector3(-0.3 * out, 0, -TAU * pow(1.0 - k, 4.0))
			q.scale = Vector3.ONE * lerpf(0.55, 1.0, grow)
		"flip":
			q.pos = Vector3(0, -0.28, 0.03) * out
			q.rot = Vector3(-3.0 * PI * (1.0 - sin(k * PI / 2.0)), 0, 0)  # vif au départ, posé à l'arrivée
			q.center = true
		"teleport":
			q.shown = k >= APPEAR
			q.scale = Vector3.ONE * lerpf(0.85, 1.0, clampf((k - APPEAR) / (1.0 - APPEAR), 0.0, 1.0))
			q.bits = k
		"echo":
			q.shown = k >= MERGE
			q.echo = k
		"pixelate":
			q.shown = k >= STEPS[1]
			q.voxels = 0 if k >= STEPS[1] else (2 if k >= STEPS[0] else 1)
			q.pos = Vector3(0, -0.06, 0) * out
		"surge":
			var slide := pow(2.0, -10.0 * k) if k < 1.0 else 0.0
			var lit := k >= STRIKE or FLICKER.filter(func(f): return k >= f).size() % 2 == 1
			q.pos = Vector3(0.3, -0.05, 0.0) * slide
			q.rot = Vector3(0, -0.6 * slide, 0.25 * slide)
			q.scale = Vector3.ONE * (1.0 + 0.08 * (1.0 - k))
			q.shown = k > 0.0 and lit
		_:
			q.pos = Vector3(0, -0.34, 0.05) * out
			q.rot = Vector3(-0.7 * out, 0, 0.18 * out)
	return q


## Transformation de la main pour la pose q, autour du point c (main ou milieu de l'outil, dans la vue).
static func hand(q: Dictionary, c: Vector3) -> Transform3D:
	var b := Basis.from_euler(q.rot).scaled(q.scale)
	return Transform3D(b, c - b * c + q.pos)
