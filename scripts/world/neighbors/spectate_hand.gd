class_name SpectateHand
extends Node
## Main de la vue d'un autre joueur (SpectateView) : ses vrais outils, à ses skins (Wire.LOOK) et sa pioche à la couleur
## de son palier, portés par une ToolDeploy comme la nôtre (animations de déploiement et d'inspection, aura, cubes,
## copies) ; elle est leur porteur (cam, world, tool, pick, bucket, vac, reskin). Gestes rejoués d'après sa pose
## interpolée : coup de pioche (Pickaxe.pose_at), seau renversé, aspirateur qui aspire (drapeau acting : vibration,
## voyant), panini mangé (bouchées d'après son avancée, SnackUse.pose_at). Réservoir de l'aspirateur rempli d'après son sac (Wire.STATUS). Caméra comme la sienne : penchée en
## glissade, secousse quand un coup porte (notre réglage de tremblement).

const ROLL := 0.06  ## inclinaison de la tête en glissade (PlayerMovement)

var world: MineFloor
var cam: Camera3D
var tool := 0  ## Player.Tool montré (ToolDeploy le lit)
var pick := Node3D.new()
var bucket := Bucket.new()
var vac := VacuumGun.new()
var snack: Node3D  ## son panini en main
var deploy := ToolDeploy.new()
var look := {}  ## liste de cosmétiques -> skin porté (Wire.LOOK)
var tier := 0  ## palier de sa pioche
var _model: Node3D  ## modèle de la pioche, sous son pivot
var _inspect := false  ## drapeau d'inspection de sa pose, à l'image d'avant
var _emote := [Emotes.NONE, 0.0]  ## son emote (Emotes.follow)
var _pending := false  ## inspection commencée chez lui, à lancer dès que l'outil est en main
var _roll := 1.0
var _sliding := false
var _trauma := 0.0


func setup(w: MineFloor, camera: Camera3D) -> void:
	world = w
	cam = camera
	deploy.worn = func(slot: String) -> String: return _worn(slot)
	deploy.tier = func() -> int: return tier
	cam.add_child(deploy)
	pick.name = "Pickaxe"
	pick.position = Pickaxe.AT
	pick.rotation = Pickaxe.POSE[0]
	deploy.add_child(pick)
	_model = Pickaxe.model(w, _head(), _worn("pickaxe"))
	pick.add_child(_model)
	bucket.name = "Bucket"
	deploy.add_child(bucket)
	bucket.shape(w, _worn("bucket"))
	vac.name = "Vacuum"
	deploy.add_child(vac)
	vac.shape(w, _worn("vacuum"))
	vac.show_tank([], 0.0, w)
	snack = Snack.model(w)
	snack.name = "Panini"
	snack.visible = false
	snack.rotation = Vector3(0.1, 0.35, 0.12)
	deploy.add_child(snack)
	deploy.setup(self)
	deploy.inspect.set_process_unhandled_input(false)  # nos touches ne sont pas les siennes
	deploy.inspect.set_process_input(false)


## Skins reçus (Wire.LOOK) : les outils se rhabillent ; celui en main rentre puis ressort, comme chez lui.
func dress(skins: Dictionary, pick_tier: int) -> void:
	if skins == look and pick_tier == tier:
		return
	deploy.restyle(func() -> bool:
		look = skins
		tier = pick_tier
		return true)


## Appelé par ToolDeploy quand les skins changent pour de bon.
func reskin() -> void:
	Pickaxe.paint(world, _model, _head(), _worn("pickaxe"))
	SkinPalettes.dress(world, bucket, "bucket", _worn("bucket"))
	SkinPalettes.dress(world, vac, "vacuum", _worn("vacuum"))
	deploy.reskin()


## Son sac (Wire.STATUS : contenu, remplissage) dans le réservoir de l'aspirateur, comme chez lui (VacuumGun).
func tank(bag: Dictionary, fill: float) -> void:
	var colors: Array[Color] = []
	var total := 0
	for m in bag:
		total += int(bag[m])
	for m in Stash.order(bag):  # au plus 100 couleurs, au prorata : le réservoir en montre dix
		for k in ceili(int(bag[m]) * 100.0 / maxi(total, 1)):
			colors.append(Economy.color(m))
	vac.show_tank(colors, fill, world)


## Un coup a porté chez lui (bloc touché) : sa vue tremble comme la sienne (Player.shake).
func shake(amount: float) -> void:
	if Settings.get_value("shake"):
		_trauma = maxf(_trauma, amount)


## Pose interpolée (PoseBuffer) : outil, gestes, caméra ; base : origine de son repère (sa salle, ou la cabine).
func drive(p: Pose, base: Vector3, delta: float) -> void:
	tool = p.tool
	if p.inspecting != _inspect:  # une fois par inspection : sa fin vient de l'animation, ou d'un arrêt chez lui
		_inspect = p.inspecting
		_pending = _inspect
		if not _inspect:
			deploy.inspect.stop()
	if _pending and deploy.steady():
		_pending = false
		deploy.inspect.start()
	var swing: Array = Pickaxe.pose_at(p.gesture) if p.tool == Player.Tool.PICKAXE else Pickaxe.POSE
	pick.rotation = swing[0]
	pick.position = swing[1]
	var g := p.gesture if p.tool == Player.Tool.BUCKET else 0.0
	bucket.position = Bucket.REST.lerp(Bucket.POUR_AT, g)
	bucket.rotation = Bucket.LOOK.lerp(Bucket.POUR, g)
	var bite := SnackUse.pose_at(p.gesture if p.tool == Player.Tool.PANINI else 0.0)
	snack.position = bite[0]
	snack.scale = Vector3.ONE * bite[1]
	var sucking := p.acting and p.tool == Player.Tool.VACUUM
	vac.nozzle.position.x = randf_range(-0.003, 0.003) if sucking else 0.0
	vac.lamp.emission_energy_multiplier = 3.0 if sucking else 0.4
	VacuumModel.pull(vac.trigger, 1.0 if sucking else 0.0)
	vac.position = VacuumGun.REST + (Vector3(0, 0.005, 0.018) if sucking else Vector3.ZERO)
	if p.sliding and not _sliding:
		_roll = [-1.0, 1.0].pick_random()
	_sliding = p.sliding
	var eye := PlayerMovement.STAND_H - 0.2 - p.crouch * (PlayerMovement.STAND_H - PlayerMovement.CROUCH_H)
	Emotes.follow(_emote, p.emote, delta)  # pioche levée, seau sur la tête (vue dedans), œil au sol (étoile)
	deploy.emote = _emote[0]
	deploy.emote_k = _emote[1]
	if _emote[0] == Emotes.STAR:
		eye = lerpf(eye, Emotes.LOW, smoothstep(0.0, 1.0, _emote[1]))
	cam.position = base + p.pos + Vector3(0, eye, 0)
	var roll := lerpf(cam.rotation.z, -ROLL * _roll if p.sliding else 0.0, minf(delta * 8.0, 1.0))
	cam.rotation = Vector3(p.pitch, p.yaw, roll)
	_trauma = maxf(_trauma - delta * Player.SHAKE_FADE, 0.0)
	var s := _trauma * _trauma * 0.06
	cam.h_offset = randf_range(-s, s)
	cam.v_offset = randf_range(-s, s)


func _worn(slot: String) -> String:
	return str(look.get(slot, Cosmetics.stock(slot)))


func _head() -> Color:
	var p := Economy.pickaxe(tier)
	return Color.html(p.color) if p.has("color") else Color(0.55, 0.56, 0.6)
