class_name SlotLever
extends StaticBody3D
## Levier de la machine à sous, seul moyen de la lancer ; contour blanc au survol. Clic gauche dessus puis on
## baisse la vue : il suit (grab / release, appelés par Player), cran après cran, et lance la machine en bout de course.
## Saisi quand elle ne peut pas jouer (surchauffe, rouleaux en marche, trop peu d'argent, éteinte), il bute au tiers de sa
## course : jamais un tirage complet pour rien. Pivote autour de x local ; origine = moyeu.

const REST := 0.3  # au repos, déjà penché vers le joueur : facile à attraper
const PULLED := 1.5  # abaissé
const PULL_PITCH := 0.28  # vue à baisser (rad) pour un tirage complet
const JAM := 0.34  # part de la course permise, bloqué
const NOTCHES := 8  # crans du cliquet sur la course

var machine: SlotMachine
var meshes: Array[MeshInstance3D] = []
var knob_mat := StandardMaterial3D.new()  # pommeau, allumé quand la machine peut jouer (SlotShow)
var held := false
var _pitch0 := 0.0
var _jammed := false
var _done := false  # en bout de course (ou de butée) depuis qu'on le tient
var _notch := 0  # crans passés : le cliquet ne claque qu'en descendant
var _hovered := false
var _tween: Tween


func setup(m: SlotMachine, w: MineFloor) -> void:
	machine = m
	rotation.x = REST
	var arm := MeshInstance3D.new()
	arm.mesh = Shapes.box(Vector3(0.035, 0.46, 0.035))
	arm.position.y = 0.23
	arm.material_override = w.surface("steel", Color(0.72, 0.73, 0.76))
	var knob := MeshInstance3D.new()
	knob.mesh = Shapes.box(Vector3.ONE * 0.1)
	knob.position.y = 0.49
	knob.rotation.y = 0.06
	knob_mat.albedo_color = Color(0.8, 0.03, 0.03)
	knob_mat.emission_enabled = true
	knob_mat.emission = SlotCabinet.RED
	knob.material_override = knob_mat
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
	_jammed = not machine.usable()
	_done = false
	_notch = 0
	_pitch0 = machine.world.player.cam.rotation.x


## Relâché : il remonte tout seul.
func release() -> void:
	held = false
	if _notch > 0:
		machine.world.sfx.at("synth_slot_return", global_position, -15.0 if _jammed else -12.0, 0.05)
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
	var end := JAM if _jammed else 1.0
	var p := clampf((_pitch0 - machine.world.player.cam.rotation.x) / PULL_PITCH, 0.0, end)
	rotation.x = lerpf(REST, PULLED, p)
	if int(p * NOTCHES) > _notch:
		_notch = int(p * NOTCHES)
		machine.world.sfx.at("synth_slot_notch", global_position, -13.0, 0.06)
	if p < end or _done:
		return
	_done = true
	if not _jammed and machine.spin():
		machine.world.sfx.at("synth_slot_lever", global_position, -11.0, 0.04)
	else:
		machine.jam()
