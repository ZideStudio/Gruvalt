class_name Hologram
extends Node3D
## Hologramme d'un autre membre du groupe dans notre salle (Holograms) : à la place qu'il occupe dans la sienne (même
## taille de salle partout), d'après ses poses (PoseBuffer : interpolées, un peu en retard). Son corps (HologramRig) et
## la main de sa vue (SpectateHand : ses vrais outils, leurs gestes, déploiements et inspections, à ses skins reçus
## mais à la couleur de l'hologramme), rendus à part en basse résolution (HologramView) ; son pseudo au-dessus de la
## tête, ses faisceaux (HologramBeams), le Roombot qui le porte (HologramBot), les blocs qui le portent (HologramSlabs). Toujours en dissolution de pixels, jamais en simple opacité :
## - presence, la dissolution en pixels, qui file vers 0 ou 1 en FADE s : à 0 quand notre salle n'en montre pas
##   (Holograms.open : le 0, un boss, une épreuve, notre trajet ; en épreuve commune, ceux qui n'y sont pas), quand il
##   n'envoie plus rien depuis STALE s (son épreuve, son boss, son 0 : l'émetteur se tait) ou que son état de membre le
##   dit, quand il entre dans sa cabine (reportée sur la nôtre : il y entre en se dissolvant) et quand il est dans nos
##   blocs (pas en épreuve commune : les blocs y divergent, les nôtres le cachent) ; figé le temps du fondu ;
## - near, au rapprochement : entier au-delà de NEAR.y m de notre œil, dissous en deçà de NEAR.x (dedans) ;
## - arrivée (sa première apparition) et départ du groupe (leave) : ses pixels viennent de la caméra de la salle la plus
##   proche, ou y repartent (HologramTransfer), au rythme de sa formation ou de sa dissolution.
## id 0 : l'hologramme de test (console holo), sans état de membre.

const STALE := 0.35
const FADE := 0.6  ## s, de l'hologramme entier à rien
const NEAR := Vector2(0.45, 1.5)
const HEIGHT := 1.83  ## axe du corps, pour la proximité et le regard
const STATE_DT := 0.25  ## s entre deux lectures de son état de membre
const BEAM_IN := 1.0  ## s, faisceaux qui apparaissent
const BEAM_OUT := 0.6
const GLITCH := Vector2(1.5, 6.0)  ## s entre deux tranches décalées
const GRIP := 6.0  ## 1/s : la main droite rejoint l'outil sorti, ou le lâche
const SWAY := Vector2(0.15, 0.04)  ## part des animations de l'outil que suit la main, et au plus (m) : les doigts le
## manient, pas le bras

var id := 0
var w: MineFloor
var view := HologramView.new()
var rig := HologramRig.new()
var hand := SpectateHand.new()
var beams := HologramBeams.new()
var transfer := HologramTransfer.new()
var bot := HologramBot.new()
var slabs := HologramSlabs.new()
var emote := HologramEmote.new()
var presence := 0.0
var near := 1.0
var beam := 0.0  ## opacité des faisceaux
var looked := false  ## regardé (Holograms) : ses faisceaux apparaissent
var leaving := false  ## parti du groupe (leave) : il se dissout vers la caméra, puis ended
var cam: SecurityCam  ## caméra la plus proche : celle qui le projette
var _poses := PoseBuffer.new()
var _target := Pose.new()
var _seen := -INF
var _local := Vector3.ZERO  ## position montrée, dans le repère de notre étage
var _shown := false
var _arrive := true  ## pas encore apparu : il arrivera par la caméra
var _forming := false  ## arrivée ou départ en cours : au rythme du transfert
var _wait := 0.0  ## s avant qu'il se forme (les premiers pixels en route)
var _state_ok := true
var _state_t := 0.0
var _glitch := 0.0
var _glitch_end := 0.0
var _grip := 0.0  ## main droite sur l'outil (0 à 1)
var _grip_at := Vector3.ZERO  ## poignée de l'outil, en global
var _hand_cam := Camera3D.new()  ## son œil, dans le monde de view : porte la main de sa vue
var _mats: Array[ShaderMaterial] = []
var _tag := HologramTag.new()
var _sounds := HologramSounds.new()
var _slide := 0.0  ## pseudo descendu à la place du statut (épreuve commune), de 0 à 1 (HologramTag.SLIDE)


func setup(world: MineFloor, member: int, tint: Color, title: String, status: String) -> void:
	w = world
	id = member
	var seed := float(absi(hash(member)) % 1000)
	_mats = [HologramShader.body(tint, seed), HologramShader.body(tint, seed + 17.0)]
	_mats[1].set_shader_parameter("stripes", 1.0)
	view.setup(self, seed)
	rig.setup(_mats[0], _mats[1])
	view.add_child(rig)
	view.add_child(bot)
	bot.setup(w, HologramShader.body(tint, seed + 31.0))
	view.add_child(slabs)
	slabs.setup(w, tint, seed + 41.0)
	view.add_child(_hand_cam)
	view.eye.current = true
	add_child(hand)
	hand.setup(w, _hand_cam)
	add_child(_tag)
	beams.setup(tint, seed)
	add_child(beams)
	transfer.setup(w, rig, tint)
	add_child(transfer)
	recolor(tint, title, status)
	_glitch = randf_range(GLITCH.x, GLITCH.y)
	visible = false


## Teinte (sa place dans l'anneau), pseudo (déjà passé par SafeText) et statut (HologramTag).
func recolor(tint: Color, title: String, status: String) -> void:
	for m in _mats:
		m.set_shader_parameter("tint", tint)
	beams.tint(tint)
	transfer.tint(tint)
	bot.tint(tint)
	slabs.tint(tint)
	_tag.write(title, status, tint)


## Ses skins reçus (Wire.LOOK) : ses animations de déploiement et d'inspection ; leurs couleurs ne se voient pas.
func dress(look: Dictionary) -> void:
	if not look.is_empty():
		hand.dress(look.skins, look.tier)


func push(p: Pose) -> void:
	if _poses.push(p):
		_seen = Time.get_ticks_msec() / 1000.0


## Départ du groupe : il se dissout, ses pixels repartent vers la caméra la plus proche ; faux s'il ne se voit pas
## (à libérer tout de suite).
func leave() -> bool:
	leaving = true
	_forming = true
	return _shown and transfer.start(w.cams.nearest(center()), true)


func _exit_tree() -> void:
	_sounds.stop(w)


## Parti et tout repris par la caméra : à libérer.
func ended() -> bool:
	return leaving and presence <= 0.0 and not transfer.running()


## Repère d'épreuve commune de sa dernière pose (Pose.trial), 0 : aucune.
func trial() -> int:
	return _target.trial


## Une image : open, notre salle le montre ; shared, nous sommes en épreuve commune (étiquette, blocs) ; cam, notre caméra.
func step(open: bool, shared: bool, cam: Camera3D, delta: float) -> void:
	transfer.step(delta)
	if _poses.empty():
		visible = false
		view.active(false)
		return
	var now := Time.get_ticks_msec() / 1000.0
	_state_t -= delta
	if _state_t <= 0.0 and id != 0:
		_state_t = STATE_DT
		_state_ok = int(Net.info(id).get("s", Wire.View.ROOM)) in [Wire.View.ROOM, Wire.View.ELEVATOR, Wire.View.TRIAL]
	var fresh := now - _seen < STALE
	if fresh:  # périmé : figé à sa dernière pose le temps du fondu
		_poses.sample(_target)
		var frame: Node3D = w.elevator.cabin if _target.in_cabin else null
		var at := _target.pos if frame == null else w.level.to_local(frame.to_global(_target.pos))
		var moved := Vector2(at.x - _local.x, at.z - _local.z).length() if _shown else 0.0
		_local = at
		rig.drive(_target, moved if moved < 2.0 and not _target.riding else 0.0, delta)  # porté : il ne marche pas
		if emote.step(_target, delta) and _shown:
			GameState.journal.group.add("seen")
		rig.emote(emote.weight(Emotes.WAVE), emote.weight(Emotes.STAR), now)
	_place()
	var here := open and fresh and _state_ok and not leaving
	var want := here and not _target.in_cabin and (shared or not _in_blocks(_local))
	if want and _arrive:  # première apparition : ses pixels viennent de la caméra, il se forme à leur arrivée
		_arrive = false
		_forming = transfer.start(w.cams.nearest(center()), false)
		_wait = HologramTransfer.FLIGHT if _forming else 0.0
	_wait -= delta
	if _wait <= 0.0:
		presence = move_toward(presence, 1.0 if want else 0.0, delta / (HologramTransfer.SPREAD if _forming else FADE))
	if _forming and not leaving and presence >= 1.0:
		_forming = false
	near = smoothstep(NEAR.x, NEAR.y, _gap(cam.global_position))
	var dissolve := presence * near
	_shown = dissolve > 0.001
	visible = _shown or transfer.running()
	_tag.visible = _shown
	view.active(_shown)
	_slide = move_toward(_slide, float(shared), delta / HologramTag.SLIDE) if _shown else float(shared)
	bot.flying = TrialSync.kind_of(_target.trial) == "flight"  # le Roombot volant : accroupi, il descend
	bot.step(global_position, _target.riding and (_target.posture == Pose.STAND or bot.flying), dissolve, delta)
	slabs.step(id, _local, _target, 0.0 if shared else dissolve, delta)
	_sounds.step(self, _target, here, dissolve, cam.global_position)
	beam = move_toward(beam, 1.0 if looked and _shown else 0.0, delta / (BEAM_IN if looked else BEAM_OUT))
	if not _shown:
		return
	_hold(delta)
	for m in _mats:
		m.set_shader_parameter("presence", dissolve)
	view.frame(cam, center(), slabs.reach(global_position))
	_tag.place(rig.top(), presence * near, smoothstep(0.0, 1.0, _slide))
	_flicker(cam, now, delta)


## Faisceaux : de l'objectif de sa caméra (Holograms l'a choisie) vers son corps.
func shine() -> void:
	var strength := beam * presence * near
	if cam == null or strength <= 0.001:
		beams.visible = false
		return
	beams.visible = true
	beams.draw(cam.lens(), rig.points(), strength)


## Milieu du corps, en global.
func center() -> Vector3:
	return global_transform * Vector3(0, HEIGHT / 2, 0)


## Distance du rayon (from, dir unitaire, sur reach m) à l'axe du corps ; INF s'il n'y passe pas.
func aim_gap(from: Vector3, dir: Vector3, reach: float) -> float:
	var a := global_position
	var pts := Geometry3D.get_closest_points_between_segments(from, from + dir * reach, a, a + global_basis.y * HEIGHT)
	return pts[0].distance_to(pts[1]) if pts[0].distance_to(from) > 0.05 else INF


## Pose montrée, dans le repère de notre étage : couché, le corps pivote (mêmes décalages que RemoteAvatar).
func _place() -> void:
	var lying := _target.posture in [Pose.BED, Pose.FLOOR]
	var shift: Vector3 = RemoteAvatar.BED_SHIFT if _target.posture == Pose.BED else RemoteAvatar.FLOOR_SHIFT if lying else Vector3.ZERO
	var spot := _local + Basis(Vector3.UP, _target.yaw) * shift
	var local := Transform3D(Basis.from_euler(Vector3(PI / 2 if lying else 0.0, _target.yaw, 0.0)), spot)
	global_transform = w.level.global_transform * emote.lie(local, _target.yaw)
	rig.global_transform = global_transform  # son monde à part, aux coordonnées du nôtre


## Distance de notre œil à l'axe du corps.
func _gap(eye: Vector3) -> float:
	var a := global_position
	return eye.distance_to(Geometry3D.get_closest_point_to_segment(eye, a, a + global_basis.y * HEIGHT))


## Corps dans un bloc de notre grille (pieds, bassin, buste) : il y entre en se dissolvant.
func _in_blocks(at: Vector3) -> bool:
	var b := w.blocks
	if b == null or b.field == null or is_instance_valid(w.outdoors):
		return false
	var n := b.field.size
	var cells: Array = b.field.cells
	for y in [0.3, 0.9, 1.45]:
		var gx := roundi(at.x / MineFloor.CELL + (n - 1) / 2.0)
		var gz := roundi(at.z / MineFloor.CELL + (n - 1) / 2.0)
		var s := floori((at.y + y) / MineFloor.CELL)
		if gx < 0 or gz < 0 or gx >= n or gz >= n or s < 0:
			continue
		var cell: Array = cells[gz * n + gx]
		if s < cell.size() and cell[s] != null:
			return true
	return false


## La main de sa vue près de son corps (HologramRig.hold) : ses outils, gestes, déploiement et inspection compris ; le
## bras droit tient celui qui est sorti à sa place de repos, à peine bousculé par ces animations (SWAY). Tout ce qu'elle montre (outils, cubes, copies, aura) prend la couleur de
## l'hologramme, jamais celles des skins.
func _hold(delta: float) -> void:
	hand.drive(_target, Vector3.ZERO, delta)
	hand.deploy.emote_k = 0.0  # ses emotes passent par _hand_cam (HologramEmote.hand)
	hand.deploy.on = _target.posture not in [Pose.BED, Pose.FLOOR]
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
	_hand_cam.global_transform = emote.hand(rig, rig.hold(_target.pitch), tool)
	var held := tool != null and hand.deploy.on and tool.is_visible_in_tree() and emote.weight(Emotes.BUCKET) < 0.6
	if held:
		var rest := _hand_cam.global_transform * tool.position  # sans le déploiement ni l'inspection (deploy)
		_grip_at = rest + ((tool.global_position - rest) * SWAY.x).limit_length(SWAY.y)
	_grip = move_toward(_grip, 1.0 if held else 0.0, delta * GRIP)
	rig.reach(_grip_at, _grip)
	rig.settle()
	for g: GeometryInstance3D in _hand_cam.find_children("*", "GeometryInstance3D", true, false):
		if g.material_override != _mats[0]:
			g.material_override = _mats[0]


## De temps en temps, une tranche du corps (8 cm) décalée de quelques cm à l'écran, un instant.
func _flicker(cam: Camera3D, now: float, delta: float) -> void:
	_glitch -= delta
	if _glitch <= 0.0:
		_glitch = randf_range(GLITCH.x, GLITCH.y)
		_glitch_end = now + randf_range(0.06, 0.14)
		var screen := cam.get_viewport().get_visible_rect().size
		var at := global_transform * Vector3(0, randf_range(0.2, HEIGHT - 0.1), 0)
		var lo := cam.unproject_position(at - global_basis.y * 0.04) / screen
		var hi := cam.unproject_position(at + global_basis.y * 0.04) / screen
		var mid := cam.unproject_position(at) / screen
		var side := cam.unproject_position(at + cam.global_basis.x * randf_range(0.025, 0.06)) / screen
		view.glitch(Vector2(minf(lo.y, hi.y), maxf(lo.y, hi.y)), (side.x - mid.x) * (1.0 if randf() < 0.5 else -1.0))
	elif _glitch_end > 0.0 and now >= _glitch_end:
		_glitch_end = 0.0
		view.glitch(Vector2(-1, -1), 0.0)
