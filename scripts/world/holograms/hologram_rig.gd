class_name HologramRig
extends Node3D
## Corps d'un hologramme (Hologram) et son animation, d'après la pose interpolée (PoseBuffer) : un personnage réaliste,
## pièces lisses articulées (HologramBody : cou, avant-bras, mains, jambes, pieds ; tête HologramHead) qui suit le
## tangage ; bassin, buste et arrière-bras d'un seul maillage à peau sur un squelette (settle) : les bras sortent du
## buste sans trait. Marche : pas calés sur la distance parcourue, genou qui plie quand la jambe revient, bassin qui
## descend quand les jambes s'écartent (pieds au sol), bras en balancier ; allure lissée, sans à-coup. Accroupi : bassin
## abaissé et reculé, genoux pliés par une IK à deux segments (pieds posés), buste penché, la tête et les bras
## compensent. Saut (jambes repliées), glissade (buste en arrière), assis, couché ; bras selon l'outil
## (RemoteAvatar.arms). Outil en main : sa main de vue près du corps (hold), le bras droit plié qui le tient (reach).
## Origine aux pieds, face vers -z.

const ANKLE := 0.07
const THIGH := 0.43  ## cuisse et tibia, de même longueur (IK)
const HIP_DROP := 0.03  ## hanches sous le milieu du bassin
const HIP_Y := ANKLE + THIGH * 2.0 + HIP_DROP
const HIP_X := 0.1
const SHOULDER := Vector3(0.19, 0.47, 0.0)  ## depuis le bassin, au bord du buste : le bras en sort, sans épaule
const UPPER := 0.3
const FORE := 0.27
const PALM := 0.07  ## du poignet au creux de la main
const NECK := 0.58  ## base du cou, depuis le bassin
const STRIDE := 1.9  ## m par cycle (deux pas)
const SWING := 0.45  ## balancement des cuisses (rad)
const KNEE := 0.75  ## flexion du genou quand la jambe revient (rad)
const SQUAT := 0.42  ## bassin abaissé, accroupi au plus bas (m)
const BACK := 0.1  ## bassin reculé, accroupi (m)
const LEAN := 0.7  ## buste penché, accroupi (rad)
const SEAT := 0.98  ## bassin assis sur la lunette des toilettes (Toilet, à l'échelle SCALE : ~0,88 m) (m)
const SIT_THIGH := 1.45  ## assis : cuisses vers l'avant, à peine tombantes (rad)
const SIT_KNEE := 1.25  ## assis : tibias pendants au bord, pieds au-dessus du sol (rad)
const SIT_LEAN := 0.25  ## assis : buste penché en avant (rad)
const SIT_ARM := 0.2  ## assis : arrière-bras vers l'avant, les avant-bras posés sur les cuisses (rad)
const SIT_ELBOW := 0.8
const SMOOTH := 10.0  ## lissage des allures (1/s)
const HOLD := Vector3(-0.12, 0.68, 0.2)  ## origine de sa main de vue, depuis le bassin : sous l'œil, en retrait
const TILT := 0.6  ## part de son tangage que suit sa main de vue
const PITCH := Vector2(-0.35, 0.45)  ## tangage de sa main de vue (rad) : l'outil reste devant lui

var plain: ShaderMaterial  ## tête, cou, mains, pieds
var footfall := false  ## un pied vient de se poser (HologramSounds le prend)
var striped: ShaderMaterial  ## tenue rayée : bassin, buste, bras, jambes
var _pelvis := Node3D.new()
var _torso := Node3D.new()
var _head := Node3D.new()
var _visor := Node3D.new()  ## lunettes RA (Pose.glasses) : bandeau devant les yeux et branches, en pavés
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _ankles: Array[Node3D] = []
var _skeleton := Skeleton3D.new()
var _bones: Array[Node3D] = []  ## pivots recopiés dans les os du tronc, dans leur ordre
var _spots: Array = []  ## [pivot, bas, haut, demi-largeur] : où tirer un point du corps (spot)
var _step := 0.0
var _pace := 0.0
var _air := 0.0
var _slide := 0.0
var _sit := 0.0


func setup(a: ShaderMaterial, b: ShaderMaterial) -> void:
	plain = a
	striped = b
	add_child(_pelvis)
	_pelvis.add_child(_torso)
	_part(_torso, "neck", Vector3(0, NECK, 0.01), plain)
	_head.position = Vector3(0, NECK + 0.05, 0.01)
	_torso.add_child(_head)
	var skull := MeshInstance3D.new()
	skull.mesh = HologramHead.mesh()
	skull.material_override = plain
	skull.position = Vector3(0, 0.12, -0.005)
	_head.add_child(skull)
	_head.add_child(_visor)
	for v in [[Vector3(0.17, 0.03, 0.016), Vector3(0, 0.135, -0.116)], [Vector3(0.012, 0.016, 0.1), Vector3(-0.094, 0.138, -0.066)],
			[Vector3(0.012, 0.016, 0.1), Vector3(0.094, 0.138, -0.066)]]:
		var part := MeshInstance3D.new()
		part.mesh = Shapes.box(v[0])
		part.material_override = plain
		part.position = v[1]
		_visor.add_child(part)
	_visor.visible = false
	for side in [-1.0, 1.0]:
		var sh := _pivot(_torso, Vector3(SHOULDER.x * side, SHOULDER.y, 0))
		var el := _pivot(sh, Vector3(0, -UPPER, 0))
		_part(el, "fore", Vector3.ZERO, striped)
		var hand := _pivot(el, Vector3(0, -FORE, 0))
		_part(hand, "hand", Vector3.ZERO, plain)
		_part(hand, "thumb", Vector3(-0.012 * side, -0.04, -0.03), plain).rotation = Vector3(0.55, 0, 0.12 * side)
		var hip := _pivot(_pelvis, Vector3(HIP_X * side, -HIP_DROP, 0))
		_part(hip, "thigh", Vector3.ZERO, striped)
		var knee := _pivot(hip, Vector3(0, -THIGH, 0))
		_part(knee, "shin", Vector3.ZERO, striped)
		var ankle := _pivot(knee, Vector3(0, -THIGH, 0))
		_part(ankle, "foot", Vector3.ZERO, plain)
		_shoulders.append(sh)
		_elbows.append(el)
		_hands.append(hand)
		_hips.append(hip)
		_knees.append(knee)
		_ankles.append(ankle)
		_spots.append_array([[sh, -0.3, 0.0, 0.045], [el, -0.27, 0.0, 0.04], [hand, -0.15, 0.0, 0.03],
			[hip, -0.43, 0.0, 0.07], [knee, -0.43, 0.0, 0.05], [ankle, -0.07, 0.0, 0.05]])
	_spots.append_array([[_pelvis, -0.1, 0.1, 0.14], [_torso, 0.05, 0.55, 0.15], [_torso, 0.05, 0.55, 0.15],
		[_head, 0.02, 0.26, 0.08]])
	_trunk()


## Pose à montrer ; moved : distance parcourue au sol depuis l'image d'avant (m).
func drive(p: Pose, moved: float, delta: float) -> void:
	var k := 1.0 - exp(-SMOOTH * delta)
	_visor.visible = p.glasses
	var stand := p.posture == Pose.STAND
	var walk := minf(moved / maxf(delta, 0.001) / Player.SPEED, 1.0) if p.on_floor and stand and not p.sliding else 0.0
	_pace = lerpf(_pace, walk, k)
	_air = lerpf(_air, 0.0 if p.on_floor or not stand else 1.0, k)
	_slide = lerpf(_slide, 1.0 if p.sliding and stand else 0.0, k)
	_sit = lerpf(_sit, 1.0 if p.posture == Pose.SIT else 0.0, k)
	var foot := floori(_step / PI)
	_step = fmod(_step + moved / STRIDE * TAU, TAU)
	if floori(_step / PI) != foot and _pace > 0.25 and p.on_floor:
		footfall = true
	var c := p.crouch if stand else 0.0
	var spread := SWING * _pace * absf(sin(_step))
	var hip_y := HIP_Y - c * SQUAT - THIGH * 2.0 * (1.0 - cos(spread))  # jambes écartées : le bassin descend
	var back := c * BACK
	var lean := LEAN * c - 0.35 * _slide + 0.06 * _pace
	hip_y = lerpf(hip_y, SEAT, _sit)
	_pelvis.position = Vector3(0, hip_y, back * (1.0 - _sit))
	lean = lerpf(lean, SIT_LEAN, _sit)
	_torso.rotation.x = -lean
	var lying := p.posture in [Pose.BED, Pose.FLOOR]
	# IK : de la hanche au pied, posé sous elle (un peu devant, accroupi)
	var h := maxf(hip_y - HIP_DROP - ANKLE, 0.05)
	var reach_leg := minf(Vector2(h, back).length(), THIGH * 2.0 - 0.001)
	var flex := 0.0 if lying else PI - acos(clampf(1.0 - reach_leg * reach_leg / (2.0 * THIGH * THIGH), -1.0, 1.0))
	var tilt := atan2(back, h)
	for i in 2:
		var phase := _step + i * PI
		var thigh := tilt + flex / 2.0 + sin(phase) * SWING * _pace + 0.5 * _air + (0.8 if i == 0 else 0.1) * _slide
		var knee := flex + (maxf(cos(phase), 0.0) * KNEE + 0.08) * _pace + 0.9 * _air
		thigh = lerpf(thigh, SIT_THIGH, _sit)
		knee = lerpf(knee, SIT_KNEE, _sit)
		_hips[i].rotation.x = thigh
		_knees[i].rotation.x = -knee
		_ankles[i].rotation.x = knee - thigh  # pied à plat
	var arms := RemoteAvatar.arms(p, sin(_step) * SWING * _pace)
	var comp := lean  # le buste penche, les bras restent pendants
	_shoulders[1].rotation = Vector3(arms.x + comp + SIT_ARM * _sit, 0, 0.07)
	_shoulders[0].rotation = Vector3(arms.y + comp + SIT_ARM * _sit, 0, -0.07)
	_elbows[1].rotation = Vector3(lerpf(0.3, SIT_ELBOW, _sit), 0, 0)
	_elbows[0].rotation = Vector3(lerpf(0.25 + 0.2 * _pace, SIT_ELBOW, _sit), 0, 0)
	var look := p.pitch - PI / 2 if p.posture == Pose.BED else p.pitch  # au lit, regarder le plafond : tête droite
	_head.rotation.x = clampf(look, -1.0, 0.8) * 0.7 + comp


## Emotes (HologramEmote) par-dessus drive : wave, la main gauche levée qui s'agite ; star, couché bras et jambes
## écartés, tout droit, tête dans l'axe. t : horloge (s).
func emote(wave: float, star: float, t: float) -> void:
	if wave > 0.0:
		_shoulders[0].rotation = _shoulders[0].rotation.lerp(Vector3(0.0, 0.0, -2.5), wave)
		_elbows[0].rotation = _elbows[0].rotation.lerp(Vector3(0.0, 0.0, -0.35 + 0.45 * sin(t * 9.0)), wave)
	if star <= 0.0:
		return
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_shoulders[i].rotation = _shoulders[i].rotation.lerp(Vector3(0.0, 0.0, 2.1 * side), star)
		_elbows[i].rotation = _elbows[i].rotation.lerp(Vector3.ZERO, star)
		_hips[i].rotation = _hips[i].rotation.lerp(Vector3(0.0, 0.0, 0.45 * side), star)
		_knees[i].rotation = _knees[i].rotation.lerp(Vector3.ZERO, star)
		_ankles[i].rotation = _ankles[i].rotation.lerp(Vector3.ZERO, star)
	_torso.rotation.x = lerpf(_torso.rotation.x, 0.0, star)
	_head.rotation.x = lerpf(_head.rotation.x, 0.0, star)


## Un point dans le repère du buste, en global.
func torso_point(v: Vector3) -> Vector3:
	return _torso.to_global(v)


## Repère de la tête (pivot à la base du crâne), en global.
func head_frame() -> Transform3D:
	return _head.global_transform


## Repère de la main de sa vue (SpectateHand), en global : ses outils devant lui, près du corps (le bras plié), qui
## suivent à peine son regard.
func hold(pitch: float) -> Transform3D:
	var tilt := clampf(pitch * TILT, PITCH.x, PITCH.y)
	return Transform3D(global_basis * Basis(Vector3.RIGHT, tilt), _torso.to_global(HOLD))


## Bras droit (side 1) ou gauche (0) vers grip (global : la poignée de l'outil en main, un bouton) : IK à deux
## segments, coude bas et un peu en dehors (arrière-bras vers le bas et l'avant, avant-bras qui remonte) ;
## weight 0 : le bras de drive, 1 : la main sur la poignée.
func reach(grip: Vector3, weight: float, side_k := 1) -> void:
	if weight <= 0.001:
		return
	var mirror := 1.0 if side_k == 1 else -1.0
	var s := _shoulders[side_k].global_position
	var to := grip - s
	var d := clampf(to.length() - PALM, 0.05, UPPER + FORE - 0.002)
	var dir := to.normalized() if to.length() > 0.001 else -global_basis.y
	var cos_a := clampf((UPPER * UPPER + d * d - FORE * FORE) / (2.0 * UPPER * d), -1.0, 1.0)
	var pole := global_basis * Vector3(0.3 * mirror, -1.0, 0.05)
	var side := pole - dir * pole.dot(dir)
	side = side.normalized() if side.length() > 0.001 else global_basis.x
	var elbow := s + (dir * cos_a + side * sqrt(1.0 - cos_a * cos_a)) * UPPER
	var up := (s - elbow).normalized()
	var fore := (elbow - (s + dir * d)).normalized()
	var hinge := up.cross(fore) * mirror  # bras gauche : le même pli, en miroir
	hinge = hinge.normalized() if hinge.length() > 0.01 else global_basis.x
	_aim(_shoulders[side_k], Basis(hinge, up, hinge.cross(up)), weight)
	_aim(_elbows[side_k], Basis(hinge, fore, hinge.cross(fore)), weight)


## Les pivots du tronc dans ses os, après drive et reach : sa peau suit.
func settle() -> void:
	for i in _bones.size():
		_skeleton.set_bone_pose_position(i, _bones[i].position)
		_skeleton.set_bone_pose_rotation(i, _bones[i].quaternion)


## Un point du corps au hasard (HologramTransfer) : [pivot, décalage local], qui le suit ; to_global du pivot le place.
func spot() -> Array:
	var p: Array = _spots.pick_random()
	var off := Vector3(randf_range(-p[3], p[3]), randf_range(p[1], p[2]), randf_range(-p[3], p[3]) * 0.7)
	return [p[0], off]


## Points d'arrivée des faisceaux, en global : sommet de la tête, buste, mains, pieds.
func points() -> Array[Vector3]:
	var out: Array[Vector3] = [_head.to_global(Vector3(0, 0.25, 0)), _torso.to_global(Vector3(0, 0.4, -0.12))]
	for i in 2:
		out.append(_hands[i].to_global(Vector3(0, -0.08, 0)))
		out.append(_ankles[i].to_global(Vector3(0, -ANKLE / 2, -0.12)))
	return out


## Sommet de la tête, en global : le pseudo flotte au-dessus.
func top() -> Vector3:
	return _head.to_global(Vector3(0, 0.27, 0))


## Pivot n vers la base globale want (sa pièce le long de -y), mêlée à sa pose actuelle selon weight.
func _aim(n: Node3D, want: Basis, weight: float) -> void:
	var local := (n.get_parent_node_3d().global_basis.orthonormalized().inverse() * want.orthonormalized())
	n.quaternion = n.quaternion.slerp(local.get_rotation_quaternion(), weight)


## Bassin, buste et arrière-bras (HologramBody.trunk) : un os par pivot, au repos à sa place.
func _trunk() -> void:
	_bones = [_pelvis, _torso, _shoulders[0], _shoulders[1]]
	var rests := [Vector3(0, HIP_Y, 0), Vector3.ZERO, Vector3(-SHOULDER.x, SHOULDER.y, 0), SHOULDER]
	add_child(_skeleton)
	for i in _bones.size():
		_skeleton.add_bone("b%d" % i)
		_skeleton.set_bone_parent(i, [-1, 0, 1, 1][i])
		_skeleton.set_bone_rest(i, Transform3D(Basis(), rests[i]))
	_skeleton.reset_bone_poses()
	var m := MeshInstance3D.new()
	m.mesh = HologramBody.trunk(HIP_Y, SHOULDER)
	m.material_override = striped
	_skeleton.add_child(m)
	m.skin = _skeleton.create_skin_from_rest_transforms()
	m.skeleton = NodePath("..")


func _pivot(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


func _part(parent: Node3D, part: String, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = HologramBody.mesh(part)
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	return m
