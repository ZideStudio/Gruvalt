class_name InspectAnims
extends RefCounted
## Inspection de l'outil en main (ToolInspect) : une variante de son animation de déploiement (DeployAnims), même forme
## de pose, à l'avancement t (0 à 1). Elle part de l'outil en main et y revient (pose de repos aux deux bouts, vitesse
## nulle) : rien ne sort ni ne rentre.
## - Levée : l'outil se lève et pivote pour montrer son flanc, puis se repose.
## - Moulinet : un tour autour de la main, un peu soulevé et grandi.
## - Double salto : deux tours sur l'axe x autour de son milieu, depuis la pose en main, en sautillant.
## - Téléportation : l'outil part en cubes qui s'écartent, tournent, puis se reforment en lui.
## - Écho : les trois copies sortent de l'outil, resté en main, puis s'y refondent.
## - Pixelisation : moyens pixels, gros pixels en pivotant, moyens, net.
## - Surtension : le tube grésille et clignote, puis reprend (l'aura flamboie, STRIKE) d'un léger sursaut.

const STRIKE := 0.42  # Surtension : le tube reprend, l'aura flamboie (ToolInspect)
const FLICKER := [0.1, 0.13, 0.2, 0.26, 0.31, 0.36]  # bascules éteint / allumé avant STRIKE
const STEPS := [0.12, 0.24, 0.76, 0.88]  # Pixelisation : moyens, gros, moyens, net
const LOW_BITS := 0.15  # Téléportation : avancement des cubes au plus loin (DeployAnims.pose « teleport »)
const LOW_ECHO := 0.3  # Écho : avancement des copies au plus loin


static func pose(id: String, t: float) -> Dictionary:
	t = clampf(t, 0.0, 1.0)
	var bump := sin(PI * t) * sin(PI * t)  # 0, 1 au milieu, 0 : départ et arrivée sans à-coup
	var hold := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.7, 1.0, t))  # plateau : tenu, le temps de regarder
	var turn := smoothstep(0.0, 1.0, t)
	var q := {"pos": Vector3.ZERO, "rot": Vector3.ZERO, "scale": Vector3.ONE, "shown": true}
	match id:
		"flourish":
			q.pos = Vector3(0.04, 0.06, 0.0) * bump
			q.rot = Vector3(-0.2 * bump, 0, TAU * turn)
			q.scale = Vector3.ONE * (1.0 + 0.08 * bump)
		"flip":
			q.pos = Vector3(0, 0.1, 0) * bump
			q.rot = Vector3(2.0 * TAU * turn, 0, 0)
			q.center = true
		"teleport":
			var k := 1.0 - (1.0 - LOW_BITS) * bump
			q.shown = k >= DeployAnims.APPEAR
			q.bits = k
			q.rot = Vector3(0, TAU * smoothstep(0.25, 0.75, t), 0)  # le nuage tourne pendant que l'outil n'y est plus
			q.scale = Vector3.ONE * lerpf(0.85, 1.0, clampf((k - DeployAnims.APPEAR) / (1.0 - DeployAnims.APPEAR), 0.0, 1.0))
		"echo":
			q.echo = DeployAnims.MERGE + ToolGhosts.FADE - (DeployAnims.MERGE + ToolGhosts.FADE - LOW_ECHO) * bump
			q.pos = Vector3(0, 0.03, 0) * bump
			q.rot = Vector3(0, 0.25 * sin(TAU * t), 0)
		"pixelate":
			var v := 0
			if t >= STEPS[0] and t < STEPS[3]:
				v = 1 if t >= STEPS[1] and t < STEPS[2] else 2
			q.voxels = v
			q.shown = v == 0
			q.pos = Vector3(0, 0.04, 0) * bump
			q.rot = Vector3(0, 0.7 * hold, 0)
		"surge":
			var lit := t >= STRIKE or FLICKER.filter(func(f): return t >= f).size() % 2 == 0
			var buzz := 0.004 * sin(t * 140.0) * (1.0 - smoothstep(0.3, STRIKE, t)) * bump  # grésille jusqu'à la reprise
			var jolt := maxf(0.0, 1.0 - absf(t - STRIKE) / 0.12)  # sursaut à la reprise
			q.pos = Vector3(0.05 * bump + buzz, buzz * 0.5, 0)
			q.rot = Vector3(0, -0.25 * bump, 0.12 * bump)
			q.scale = Vector3.ONE * (1.0 + 0.07 * jolt)
			q.shown = lit
		_:
			q.pos = Vector3(-0.05, 0.07, 0.04) * hold
			q.rot = Vector3(0.35 * hold, -1.1 * hold, -0.2 * hold)
	return q
