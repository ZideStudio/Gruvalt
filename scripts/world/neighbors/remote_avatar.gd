class_name RemoteAvatar
extends Node3D
## Silhouette d'un autre joueur (multijoueur) : un mannequin noir et mat, en capsules, avec l'outil qu'il tient, piloté
## par sa pose reçue (Pose, Wire.POSE). Vu à travers les vitres embuées, il ne doit se lire qu'en ombre chinoise :
## posture (accroupi, saut, assis aux toilettes, couché), outil en main (panini compris), geste, emotes (Emotes :
## signe de la main gauche, pioche levée, seau retourné sur la tête, étoile au sol). Interpolé entre les poses reçues (PoseBuffer : 20 par seconde, pas
## forcément toutes, un peu en retard) ; caché en cabine, ou sans nouvelle depuis STALE secondes.

const STALE := 1.0
const SHOULDER := Vector3(0.21, 1.42, 0.0)
const HIP := Vector3(0.1, 0.88, 0.0)
const ARM := 0.6
const LEG := 0.94
const STRIDE := 2.4  ## m par cycle de pas
const SWING := 0.4  ## balancement des jambes (rad)
const SIT_LEGS := 1.25  ## assis : cuisses vers l'avant (rad)
const BED_SHIFT := Vector3(0, 0.2, -1.68)  ## couché au lit : du point du joueur (SleepSequence) à ses pieds, tête sur l'oreiller
const FLOOR_SHIFT := Vector3(0, 0.2, 0)  ## endormi au sol : le corps posé, pas enfoncé

var present := false  ## son propriétaire (Neighbors) le veut visible
var _poses := PoseBuffer.new()
var _target := Pose.new()
var _seen := -INF
var _step := 0.0
var _upper := Node3D.new()
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _tools := {}  ## Player.Tool -> modèle tenu
var _emote := [Emotes.NONE, 0.0]  ## son emote (Emotes.follow)
var _helmet := Node3D.new()  ## seau retourné sur la tête (emote)

static var _black: StandardMaterial3D


func _ready() -> void:
	_upper.position.y = HIP.y
	add_child(_upper)
	_part(_upper, _capsule(0.17, 0.72), Vector3(0, 1.2 - HIP.y, 0), Vector3(1.3, 1, 0.75))  # tronc
	_part(_upper, _sphere(0.13), Vector3(0, 1.67 - HIP.y, 0))  # tête
	for side in [-1.0, 1.0]:
		_legs.append(_limb(self, Vector3(HIP.x * side, HIP.y, 0), _capsule(0.09, LEG)))
		_arms.append(_limb(_upper, Vector3(SHOULDER.x * side, SHOULDER.y - HIP.y, 0), _capsule(0.055, ARM)))
	for t in [Player.Tool.PICKAXE, Player.Tool.BUCKET, Player.Tool.VACUUM, Player.Tool.PANINI]:
		var m := tool_model(t, material())
		m.position.y = -ARM
		_arms[1].add_child(m)
		_tools[t] = m
	var pail := CylinderMesh.new()  # l'ouverture en bas
	pail.top_radius = 0.12
	pail.bottom_radius = 0.16
	pail.height = 0.3
	_part(_helmet, pail, Vector3.ZERO)
	_upper.add_child(_helmet)
	visible = false


## Nouvelle pose reçue ; une plus ancienne que la dernière est ignorée.
func push(p: Pose) -> void:
	if _poses.push(p):
		_seen = Time.get_ticks_msec() / 1000.0


func _process(delta: float) -> void:
	var fresh := Time.get_ticks_msec() / 1000.0 - _seen < STALE
	var was := visible
	visible = present and fresh and _poses.sample(_target) and not _target.in_cabin
	if not visible:
		return
	var lying := _target.posture in [Pose.BED, Pose.FLOOR]
	var shift: Vector3 = BED_SHIFT if _target.posture == Pose.BED else FLOOR_SHIFT if lying else Vector3.ZERO
	var spot := _target.pos + Basis(Vector3.UP, _target.yaw) * shift
	Emotes.follow(_emote, _target.emote, delta)
	var star := _weight(Emotes.STAR)
	var before := position if was else spot
	position = spot
	rotation = Vector3(PI / 2 if lying else 0.0, _target.yaw, 0.0)  # couché sur le dos, la tête derrière lui
	if star > 0.0:
		transform = Emotes.starfish(spot, _target.yaw, star, FLOOR_SHIFT.y)
	var flat := Vector2(position.x - before.x, position.z - before.z).length() / maxf(delta, 0.001)
	var pace := minf(flat / Player.SPEED, 1.0) if _target.on_floor and _target.posture == Pose.STAND and star <= 0.0 else 0.0
	_step = fmod(_step + flat * delta / STRIDE * TAU, TAU)
	var drop := _target.crouch * (PlayerMovement.STAND_H - PlayerMovement.CROUCH_H) if _target.posture == Pose.STAND else 0.0
	_upper.position.y = HIP.y - drop
	var s := sin(_step) * SWING * pace
	for i in 2:
		_legs[i].position.y = HIP.y - drop
		_legs[i].rotation.x = s if i == 0 else -s
		_legs[i].scale.y = maxf((HIP.y - drop) / HIP.y, 0.3)
		if _target.posture == Pose.SIT:
			_legs[i].rotation.x = SIT_LEGS
	var a := arms(_target, s)
	_arms[1].rotation.x = a.x
	_arms[0].rotation.x = a.y
	_tools[Player.Tool.PANINI].scale = Vector3.ONE * (1.0 - 0.88 * _target.gesture * float(_target.tool == Player.Tool.PANINI))
	for t in _tools:
		_tools[t].visible = t == _target.tool
	_pose_emote(star, Time.get_ticks_msec() / 1000.0)


## Emote par-dessus la pose : bras gauche levé qui s'agite, bras droit levé (pioche), seau qui passe de la main à la
## tête en se retournant, bras et jambes écartés (étoile). t : horloge (s).
func _pose_emote(star: float, t: float) -> void:
	var wave := _weight(Emotes.WAVE)
	var bucket := _weight(Emotes.BUCKET)
	_arms[1].rotation.x = lerpf(_arms[1].rotation.x, 2.9, _weight(Emotes.PICK))
	_arms[1].rotation.x = lerpf(_arms[1].rotation.x, 0.15, bucket)
	_arms[0].rotation.x = lerpf(_arms[0].rotation.x, 0.0, wave)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_arms[i].rotation.x = lerpf(_arms[i].rotation.x, 0.0, star)
		_arms[i].rotation.z = 2.1 * side * star
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, 0.0, star)
		_legs[i].rotation.z = 0.45 * side * star
	_arms[0].rotation.z += (-2.5 + 0.35 * sin(t * 9.0)) * wave
	_helmet.visible = bucket > 0.01
	_tools[Player.Tool.BUCKET].visible = _target.tool == Player.Tool.BUCKET and not _helmet.visible
	if _helmet.visible:
		var hand := _arms[1].transform * Vector3(0, -ARM, 0)
		_helmet.position = hand.lerp(Vector3(0, 1.72 - HIP.y, 0), bucket)
		_helmet.rotation.x = PI * (1.0 - bucket)


## Avancée adoucie de l'emote e, 0 si une autre se joue.
func _weight(e: int) -> float:
	return smoothstep(0.0, 1.0, _emote[1]) if _emote[0] == e else 0.0


## Bras levés vers l'avant (rad, depuis le bras pendant) : (droit, gauche), selon l'outil en main et son geste ; swing,
## balancement de la marche. Partagé avec les hologrammes (HologramRig).
static func arms(p: Pose, swing: float) -> Vector2:
	var right := -swing * 0.6
	var left := swing * 0.6
	match p.tool:
		Player.Tool.PICKAXE:
			right = 0.8 + p.pitch * 0.4 + Pickaxe.strike_of(p.gesture) * 1.4  # levée puis abattue
			left = right * 0.9
		Player.Tool.BUCKET:
			right = lerpf(0.2, 1.2, p.gesture)
		Player.Tool.VACUUM:
			right = clampf(PI / 2 + p.pitch, 0.15, 2.9)
			left = right * 0.8
		Player.Tool.PANINI:
			right = 2.0 if p.acting else 0.5  # porté à la bouche pendant les bouchées
	if p.posture != Pose.STAND:  # assis ou couché : bras au repos
		right = 2.0 if p.acting else 0.3
		left = 0.3
	return Vector2(right, left)


## Modèle d'un outil tenu (pioche, seau, aspirateur), dans la main (+y vers le bras).
static func tool_model(t: int, mat: Material) -> Node3D:
	var n := Node3D.new()
	n.rotation.x = -PI / 2
	match t:
		Player.Tool.PICKAXE:
			_part(n, _capsule(0.03, 0.85), Vector3(0, 0.25, 0), Vector3.ONE, mat)  # manche
			var head := MeshInstance3D.new()
			head.mesh = Shapes.box(Vector3(0.09, 0.09, 0.55))
			head.material_override = mat
			head.position = Vector3(0, 0.62, -0.06)
			n.add_child(head)
		Player.Tool.BUCKET:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.16
			cyl.bottom_radius = 0.12
			cyl.height = 0.3
			_part(n, cyl, Vector3(0, -0.12, 0), Vector3.ONE, mat)
		Player.Tool.PANINI:
			var bun := MeshInstance3D.new()
			bun.mesh = Shapes.box(Vector3(0.1, 0.06, 0.24))
			bun.material_override = mat
			bun.position = Vector3(0, 0.05, 0)
			n.add_child(bun)
		Player.Tool.VACUUM:
			_part(n, _capsule(0.075, 0.42), Vector3(0, 0.02, -0.1), Vector3.ONE, mat, Vector3(PI / 2, 0, 0))  # corps
			_part(n, _capsule(0.045, 0.3), Vector3(0, 0.02, -0.38), Vector3.ONE, mat, Vector3(PI / 2, 0, 0))  # buse
	return n


## Noir mat, sans lumière ni ombre portée : une découpe nette derrière la buée.
static func material() -> StandardMaterial3D:
	if _black == null:
		_black = StandardMaterial3D.new()
		_black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_black.albedo_color = Color(0.015, 0.015, 0.02)
	return _black


func _limb(parent: Node3D, at: Vector3, mesh: CapsuleMesh) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	parent.add_child(pivot)
	_part(pivot, mesh, Vector3(0, -mesh.height / 2, 0))
	return pivot


static func _part(parent: Node3D, mesh: Mesh, pos: Vector3, size := Vector3.ONE, mat: Material = null, rot := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat if mat else material()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = pos
	m.rotation = rot
	m.scale = size
	parent.add_child(m)


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 2
	return c


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	return s
