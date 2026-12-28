class_name FuseScrew
extends StaticBody3D
## Vis du capot du tableau électrique (FuseCover) : tournevis en main, on la tient (action principale ou E maintenus)
## et on décrit des cercles du regard autour d'elle, dans le sens antihoraire (on dévisse comme dans la vraie vie),
## comme la vanne de la fuite de gaz (TurnGesture) : flèches au survol, effacées quand on tourne bien, clignotantes à
## l'envers ; l'autre sens revisse. Lâchée, elle reste où elle en est. Sortie, elle tombe au sol de la cabine
## (FuseBox.dropped). Seulement en fin de phase 2 (Fuses.open). Calque 1 : E la voit.

const TURNS := 12.0  # rad de regard pour la sortir (près de deux tours)
const OUT := 0.014  # elle recule d'autant en sortant (m)
const TURN := -1.0  # sens pour dévisser : antihoraire, vu de face
const REACH := 1.6  # des yeux à la vis : celles du haut sont au-dessus de la tête
const SQUEAK := 0.35  # grincement, toutes les… (s)
const SEEN := 0.3  # le sens du dernier mouvement compte encore… (s)
const BLINK := 0.12
const ARROW := Color(1.0, 0.85, 0.3)

var box: FuseBox
var progress := 0.0
var held := false
var _head := Node3D.new()
var _arrows: Node3D
var _parts: Array[MeshInstance3D] = []
var _angle := NAN
var _moved := 0.0
var _wrong := false
var _blink := 0.0
var _squeak := 0.0
var _hovered := false


func build(b: FuseBox) -> void:
	box = b
	collision_layer = 1
	collision_mask = 0
	var w := b.w
	rotation.z = randf() * PI  # fente tournée au hasard
	add_child(_head)
	var hm := CylinderMesh.new()
	hm.top_radius = 0.011
	hm.bottom_radius = 0.012
	hm.height = 0.006
	hm.radial_segments = 8  # peu de facettes : DA carrée
	hm.rings = 1
	var head := MeshInstance3D.new()
	head.mesh = hm
	head.rotation.x = PI / 2
	head.material_override = w.surface("steel", Color(0.6, 0.62, 0.65))
	head.layers = MineFloor.CABIN
	_head.add_child(head)
	_parts.append(head)
	_parts.append(FuseBox.part(_head, Vector3(0.018, 0.003, 0.003), Vector3(0, 0, 0.003), w.material(Color(0.08, 0.08, 0.08))))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.04, 0.04, 0.03)
	col.shape = shape
	add_child(col)
	_arrows = TurnGesture.arrows(0.028, TURN, ARROW, 0.003, 0.5)
	_arrows.position.z = 0.012
	_arrows.visible = false
	for mi in _arrows.get_children():
		mi.layers = MineFloor.CABIN
	add_child(_arrows)


func _driver() -> bool:
	var p := box.w.player
	return p.tool == Player.Tool.SCREWDRIVER and p.deploy.steady()


func usable() -> bool:
	return box.on() and _driver()


func hint() -> String:
	if not box.on():
		return ""
	return tr("HINT_UNSCREW") if _driver() else tr("NEED_SCREWDRIVER")


func grab() -> void:
	if usable():
		held = true
		_angle = NAN


func release() -> void:
	held = false
	box.w.player.driver.twist(0.0)


func _process(delta: float) -> void:
	var w := box.w
	var hovered := usable() and (held or w.player.target == self)
	if hovered != _hovered:
		_hovered = hovered
		for mi in _parts:
			mi.material_overlay = CelShading.hover() if hovered else null
	_moved = maxf(_moved - delta, 0.0)
	_blink += delta
	_arrows.visible = hovered and (_moved <= 0.0 or (_wrong and fmod(_blink, BLINK * 2.0) < BLINK))
	if not held:
		return
	if not usable() or w.player.cam.global_position.distance_to(global_position) > REACH:
		release()
		return
	var a := TurnGesture.angle(w.player.cam, self, 0.0, 0.006)
	var spun := TurnGesture.step(_angle, a) * TURN  # antihoraire : positif, elle sort
	_angle = a
	if is_nan(spun) or is_zero_approx(spun):
		w.player.driver.twist(0.0)
		return
	_moved = SEEN
	_wrong = spun < 0.0
	progress = clampf(progress + spun / TURNS, 0.0, 1.0)
	_head.rotation.z = progress * TURNS  # antihoraire, vu de face
	_head.position.z = progress * OUT
	w.player.driver.twist(spun / maxf(delta, 0.001))
	_squeak -= absf(spun) * 3.0
	if _squeak <= 0.0:
		_squeak = SQUEAK
		w.sfx.at("synth_valve", global_position, -16.0, 0.2)
	if progress >= 1.0:
		_out()


## Sortie : elle quitte le capot et tombe ; le capot est libre à la dernière.
func _out() -> void:
	release()
	set_process(false)
	collision_layer = 0
	_arrows.visible = false
	for mi in _parts:
		mi.material_overlay = null
	GameState.screws = maxi(GameState.screws - 1, 0)
	GameState.save_game()
	box.w.sfx.at("click", global_position, -6.0, 0.1)
	box.dropped(self)
