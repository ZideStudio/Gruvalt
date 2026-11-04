class_name SlotLever
extends StaticBody3D
## Levier de la machine à sous, seul moyen de la lancer ; contour blanc au survol. Clic gauche dessus puis on
## baisse la vue : il suit (grab / release, appelés par Player) et lance la machine en bout de course.
## Pivote autour de x local ; origine = moyeu.

const REST := 0.3  # au repos, déjà penché vers le joueur : facile à attraper
const PULLED := 1.5  # abaissé
const PULL_PITCH := 0.28  # vue à baisser (rad) pour un tirage complet

var machine: SlotMachine
var meshes: Array[MeshInstance3D] = []
var held := false
var _pitch0 := 0.0
var _fired := false
var _hovered := false
var _tween: Tween


func setup(m: SlotMachine, w: MineFloor) -> void:
	machine = m
	rotation.x = REST
	var arm := MeshInstance3D.new()
	arm.mesh = Shapes.rounded_box(Vector3(0.035, 0.46, 0.035))
	arm.position.y = 0.23
	arm.material_override = w.surface("steel", Color(0.72, 0.73, 0.76))
	var knob := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.055
	ball.height = 0.11
	knob.mesh = ball
	knob.position.y = 0.48
	knob.material_override = w.material(Color(0.8, 0.08, 0.08))
	for mi in [arm, knob]:
		add_child(mi)
		meshes.append(mi)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.2, 0.62, 0.2)  # plus large que le levier : facile à viser
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.29
	add_child(col)


func grab() -> void:
	if _tween:
		_tween.kill()
	held = true
	_fired = false
	_pitch0 = machine.world.player.cam.rotation.x


## Relâché : il remonte tout seul.
func release() -> void:
	held = false
	_move([[REST, 0.4]])


func hint() -> String:
	return machine.lever_hint()


func usable() -> bool:
	return machine.usable()


func _move(steps: Array) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	for s in steps:
		_tween.tween_property(self, "rotation:x", s[0], s[1]).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	var hovered := held or machine.world.player.target == self
	if hovered != _hovered:
		_hovered = hovered
		for mi in meshes:
			mi.material_overlay = CelShading.hover() if hovered else null
	if not held:
		return
	var p := clampf((_pitch0 - machine.world.player.cam.rotation.x) / PULL_PITCH, 0.0, 1.0)
	rotation.x = lerpf(REST, PULLED, p)
	if p >= 1.0 and not _fired:
		_fired = true
		machine.spin()
