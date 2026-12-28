class_name HologramHands
extends RefCounted
## Mains d'un hologramme (Hologram) : la main de sa vue près de son corps (SpectateHand, HologramRig.hold) : ses
## outils, gestes, déploiement et inspection compris ; le bras droit tient celui qui est sorti à sa place de repos, à
## peine bousculé par ces animations (SWAY). Tout ce qu'elle montre (outils, cubes, copies, aura) prend la couleur de
## l'hologramme, jamais celles des skins. Par-dessus, un appui (press) : la main gauche ou droite va au bouton et revient
## (tri en rond, SortRing).

const GRIP := 6.0  ## 1/s : la main droite rejoint l'outil sorti, ou le lâche
const SWAY := Vector2(0.15, 0.04)  ## part des animations de l'outil que suit la main, et au plus (m) : les doigts le
## manient, pas le bras
const PUSH := 0.1  ## s : la main va au bouton
const BACK := 0.18  ## s : elle en revient (un tri du rond dure 0,3 s)

var _grip := 0.0  ## main droite sur l'outil (0 à 1)
var _grip_at := Vector3.ZERO  ## poignée de l'outil, en global
var _press_at := Vector3.ZERO  ## bouton appuyé, en global
var _press_side := 1  ## 0 : main gauche, 1 : main droite
var _press_t := -1.0  ## s depuis l'appui ; négatif : aucun


## Un appui : la main side (0 : gauche, 1 : droite) va au point at (global), puis revient.
func press(at: Vector3, side: int) -> void:
	_press_at = at
	_press_side = side
	_press_t = 0.0


## Une image : la main de sa vue, le bras qui tient l'outil, l'appui en cours ; puis la peau suit (settle).
func step(h: Hologram, target: Pose, cam: Camera3D, body: Material, delta: float) -> void:
	var hand := h.hand
	var rig := h.rig
	hand.drive(target, Vector3.ZERO, delta)
	hand.deploy.emote_k = 0.0  # ses emotes passent par cam (HologramEmote.hand)
	hand.deploy.on = target.posture not in [Pose.BED, Pose.FLOOR]
	var tool: Node3D = null
	match hand.deploy.shown:
		Player.Tool.PICKAXE:
			tool = hand.pick
		Player.Tool.BUCKET:
			tool = hand.bucket
		Player.Tool.VACUUM:
			tool = hand.vac
		Player.Tool.PANINI:
			tool = hand.snack
	cam.global_transform = h.emote.hand(rig, rig.hold(target.pitch), tool)
	var held := tool != null and hand.deploy.on and tool.is_visible_in_tree() and h.emote.weight(Emotes.BUCKET) < 0.6
	if held:
		var rest := cam.global_transform * tool.position  # sans le déploiement ni l'inspection (deploy)
		_grip_at = rest + ((tool.global_position - rest) * SWAY.x).limit_length(SWAY.y)
	_grip = move_toward(_grip, 1.0 if held else 0.0, delta * GRIP)
	rig.reach(_grip_at, _grip)
	if _press_t >= 0.0:
		_press_t += delta
		var k := _press_t / PUSH if _press_t < PUSH else 1.0 - (_press_t - PUSH) / BACK
		if k <= 0.0:
			_press_t = -1.0
		else:
			rig.reach(_press_at, smoothstep(0.0, 1.0, k), _press_side)
	rig.settle()
	for g: GeometryInstance3D in cam.find_children("*", "GeometryInstance3D", true, false):
		if g.material_override != body:
			g.material_override = body
