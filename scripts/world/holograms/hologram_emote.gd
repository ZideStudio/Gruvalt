class_name HologramEmote
extends RefCounted
## Emotes d'un hologramme (Pose.emote, Emotes), entrée et sortie à leurs durées (Emotes.follow) : signe de la main
## gauche (HologramRig.emote) ; pioche levée au-dessus de la tête (sa main de vue montée, le bras droit la suit) ; seau
## retourné sur la tête, le bras le lâche ; étoile : il bascule en arrière jusqu'au sol, la tête descend tout droit
## (les pieds glissent devant, l'œil de l'émetteur descend de même), bras et jambes écartés.

const RAISE := Vector3(0.15, 0.95, -0.05)  ## poignée de la pioche levée, dans le repère du buste
const LIFT := 0.5  ## rad : pioche levée penchée en arrière
const HELMET := Vector3(0.0, 0.31, 0.0)  ## fond du seau au-dessus du pivot de la tête : son bord à la nuque
const BACK := 0.12  ## m : couché, le dos posé sur le sol

var state := [Emotes.NONE, 0.0]  ## [emote jouée, avancée] (Emotes.follow)


## Vrai quand une emote commence (statistiques du groupe : emotes vues).
func step(p: Pose, delta: float) -> bool:
	var was: int = state[0]
	Emotes.follow(state, p.emote, delta)
	return state[0] != Emotes.NONE and state[0] != was


## Avancée adoucie de e, 0 si une autre se joue.
func weight(e: int) -> float:
	return smoothstep(0.0, 1.0, state[1]) if state[0] == e else 0.0


## Pose du corps dans le repère de l'étage : en étoile, il pivote en arrière sur ses pieds qui glissent devant.
func lie(local: Transform3D, yaw: float) -> Transform3D:
	var s := weight(Emotes.STAR)
	if s <= 0.0:
		return local
	return Emotes.starfish(local.origin, yaw, s, BACK)


## Repère de sa main de vue (Hologram._hold) : base, ou levé au-dessus de la tête (pioche), ou sur la tête (seau) ;
## tool : l'outil montré, dans ce repère.
func hand(rig: HologramRig, base: Transform3D, tool: Node3D) -> Transform3D:
	if tool == null:
		return base
	var pick := weight(Emotes.PICK)
	if pick > 0.0:
		var b := rig.global_basis * Basis(Vector3.RIGHT, LIFT)
		return base.interpolate_with(Transform3D(b, rig.torso_point(RAISE) - b * tool.position), pick)
	var bucket := weight(Emotes.BUCKET)
	if bucket > 0.0:
		var helmet := rig.head_frame() * Transform3D(Basis(Vector3.RIGHT, PI) * Basis.from_scale(tool.scale), HELMET)
		return base.interpolate_with(helmet * tool.transform.affine_inverse(), bucket)
	return base
