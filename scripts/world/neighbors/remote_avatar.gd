class_name RemoteAvatar
extends Node3D
## Silhouette d'un autre joueur (multijoueur) : un mannequin noir et mat, en capsules, avec l'outil qu'il tient, piloté
## par sa pose reçue (Pose, Wire.POSE). Vu à travers les vitres embuées, il ne doit se lire qu'en ombre chinoise :
## posture (accroupi, saut), outil en main, geste. Lissé vers la dernière pose (les paquets arrivent à 20 par seconde,
## pas forcément tous) ; caché en cabine, ou sans nouvelle depuis STALE secondes. Sert aussi l'outil de la vue d'un
## joueur (tool_model).

const STALE := 1.0
const EASE := 14.0  ## lissage de la position (1/s)
const SHOULDER := Vector3(0.21, 1.42, 0.0)
const HIP := Vector3(0.1, 0.88, 0.0)
const ARM := 0.6
const LEG := 0.94
const STRIDE := 2.4  ## m par cycle de pas
const SWING := 0.4  ## balancement des jambes (rad)

var present := false  ## son propriétaire (Neighbors) le veut visible
var _target := Pose.new()
var _seen := -INF
var _first := true
var _step := 0.0
var _upper := Node3D.new()
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _tools := {}  ## Player.Tool -> modèle tenu

static var _black: StandardMaterial3D


func _ready() -> void:
	_upper.position.y = HIP.y
	add_child(_upper)
	_part(_upper, _capsule(0.17, 0.72), Vector3(0, 1.2 - HIP.y, 0), Vector3(1.3, 1, 0.75))  # tronc
	_part(_upper, _sphere(0.13), Vector3(0, 1.67 - HIP.y, 0))  # tête
	for side in [-1.0, 1.0]:
		_legs.append(_limb(self, Vector3(HIP.x * side, HIP.y, 0), _capsule(0.09, LEG)))
		_arms.append(_limb(_upper, Vector3(SHOULDER.x * side, SHOULDER.y - HIP.y, 0), _capsule(0.055, ARM)))
	for t in [Player.Tool.PICKAXE, Player.Tool.BUCKET, Player.Tool.VACUUM]:
		var m := tool_model(t, material())
		m.position.y = -ARM
		_arms[1].add_child(m)
		_tools[t] = m
	visible = false


## Nouvelle pose reçue ; une plus ancienne que la dernière est ignorée.
func push(p: Pose) -> void:
	if not _first and not Wire.newer(p.seq, _target.seq):
		return
	var left_cabin := _target.in_cabin and not p.in_cabin  # sa position passait par la cabine : on la reprend net
	for k in ["seq", "pos", "yaw", "pitch", "crouch", "on_floor", "sliding", "in_cabin", "tool", "gesture"]:
		_target.set(k, p.get(k))
	_seen = Time.get_ticks_msec() / 1000.0
	if _first or left_cabin:
		_first = false
		position = _target.pos
		rotation.y = _target.yaw


func _process(delta: float) -> void:
	var fresh := Time.get_ticks_msec() / 1000.0 - _seen < STALE
	visible = present and fresh and not _target.in_cabin
	if not visible:
		return
	var k := 1.0 - exp(-EASE * delta)
	var before := position
	position = position.lerp(_target.pos, k)
	rotation.y = lerp_angle(rotation.y, _target.yaw, k)
	var flat := Vector2(position.x - before.x, position.z - before.z).length() / maxf(delta, 0.001)
	var pace := minf(flat / Player.SPEED, 1.0) if _target.on_floor else 0.0
	_step = fmod(_step + flat * delta / STRIDE * TAU, TAU)
	var drop := _target.crouch * (PlayerMovement.STAND_H - PlayerMovement.CROUCH_H)
	_upper.position.y = HIP.y - drop
	var s := sin(_step) * SWING * pace
	for i in 2:
		_legs[i].position.y = HIP.y - drop
		_legs[i].rotation.x = s if i == 0 else -s
		_legs[i].scale.y = maxf((HIP.y - drop) / HIP.y, 0.3)
	var pitch := _target.pitch
	var right := -s * 0.6
	var left := s * 0.6
	match _target.tool:
		Player.Tool.PICKAXE:
			right = 0.8 + pitch * 0.4 + _target.gesture * 1.4  # levée puis abattue
			left = right * 0.9
		Player.Tool.BUCKET:
			right = lerpf(0.2, 1.2, _target.gesture)
		Player.Tool.VACUUM:
			right = clampf(PI / 2 + pitch, 0.15, 2.9)
			left = right * 0.8
	_arms[1].rotation.x = right
	_arms[0].rotation.x = left
	for t in _tools:
		_tools[t].visible = t == _target.tool


## Modèle d'un outil tenu (pioche, seau, aspirateur), dans la main (+y vers le bras).
static func tool_model(t: int, mat: Material) -> Node3D:
	var n := Node3D.new()
	n.rotation.x = -PI / 2
	match t:
		Player.Tool.PICKAXE:
			_part(n, _capsule(0.03, 0.85), Vector3(0, 0.25, 0), Vector3.ONE, mat)  # manche
			var head := MeshInstance3D.new()
			head.mesh = Shapes.rounded_box(Vector3(0.09, 0.09, 0.55))
			head.material_override = mat
			head.position = Vector3(0, 0.62, -0.06)
			n.add_child(head)
		Player.Tool.BUCKET:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.16
			cyl.bottom_radius = 0.12
			cyl.height = 0.3
			_part(n, cyl, Vector3(0, -0.12, 0), Vector3.ONE, mat)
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
