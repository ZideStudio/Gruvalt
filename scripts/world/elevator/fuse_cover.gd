class_name FuseCover
extends StaticBody3D
## Capot du tableau électrique (FuseBox), sur sa charnière droite (hinge, son parent) : E ou clic maintenus, il suit
## la vue comme la porte du micro-ondes (balayer vers la droite l'ouvre, de gauche à droite) ; tant qu'une vis le
## tient (FuseScrew), il ne fait que vibrer. Lâché près de la fermeture, il se referme ; sinon il reste où on le laisse,
## sauf cabine en route : il se rabat peu à peu, de lui-même (on peut le rouvrir, il retombe). Quatre vrais trous aux
## coins, face aux entretoises du boîtier : les vis y passent, et sans elles on voit au travers. Dès la phase 3, il
## pend ouvert, sans vis : on voit les fusibles, plus rien ne se touche. Calque 1 : E le voit.

const OPEN := 1.9  # grand ouvert (rad)
const CLOSE_AT := 0.35  # lâché à moins de ça de la fermeture, il se referme
const DRAG := 1.8  # rad de capot par rad de vue balayée
const RATTLE := 0.025  # vibration, vissé (rad)
const HOLE := 0.014  # trou d'une vis (m)
const SWING := Vector2(0.15, 0.9)  # cabine en route, il se rabat : vitesse de base (rad/s), et par rad d'ouverture

var box: FuseBox
var hinge: Node3D
var dragging := false
var _yaw := 0.0
var _angle := 0.0
var _rattle := 0.0
var _tween: Tween


func build(b: FuseBox, h: Node3D) -> void:
	box = b
	hinge = h
	collision_layer = 1
	collision_mask = 0
	var w := b.w
	var size := FuseBox.SIZE
	position.x = -size.x / 2
	var plate := _plate(Vector2(size.x - 0.006, size.y - 0.006), w.material(Color(0.62, 0.63, 0.6)))
	FuseBox.part(self, Vector3(0.07, 0.07, 0.003), Vector3(0, 0.1, 0.0075), w.material(Color(0.95, 0.78, 0.1)))
	var mark := Label3D.new()
	mark.text = "!"
	mark.font = UiKit.TEXT_FONT
	mark.font_size = UiKit.size(40)
	mark.pixel_size = 0.0012
	mark.outline_size = 0
	mark.modulate = Color(0.05, 0.05, 0.05)
	mark.position = Vector3(0, 0.1, 0.01)
	mark.layers = MineFloor.CABIN
	add_child(mark)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y, 0.02)
	col.shape = shape
	add_child(col)
	if Fuses.fixed():  # la chute l'a cabossé et laissé ouvert : un pli en travers, une trace de suie
		hinge.rotation.y = OPEN * 0.85
		plate.rotation.x = 0.05
		FuseBox.part(self, Vector3(size.x * 0.6, 0.05, 0.002), Vector3(-0.04, -0.08, 0.008), w.material(Color(0.2, 0.19, 0.18)))
	var corners := corners()
	for k in corners.size():
		if k >= 4 - GameState.screws and not Fuses.fixed():  # les premières sont déjà dévissées
			var s := FuseScrew.new()
			s.position = Vector3(corners[k].x, corners[k].y, 0.008)
			add_child(s)
			s.build(b)


## Plaque percée aux quatre coins (vrais trous) : bandes pleines entre les rangées de trous, et entre les trous.
func _plate(size: Vector2, mat: Material) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var c: Vector2 = corners()[3]
	var r := HOLE / 2.0
	var xs := [-size.x / 2, -c.x - r, -c.x + r, c.x - r, c.x + r, size.x / 2]
	var ys := [-size.y / 2, -c.y - r, -c.y + r, c.y - r, c.y + r, size.y / 2]
	for j in 5:
		var h: float = ys[j + 1] - ys[j]
		var y: float = (ys[j] + ys[j + 1]) / 2
		if j % 2 == 0:
			FuseBox.part(root, Vector3(size.x, h, 0.012), Vector3(0, y, 0), mat)
			continue
		for i in [0, 2, 4]:  # rangée des trous : entre eux seulement
			FuseBox.part(root, Vector3(xs[i + 1] - xs[i], h, 0.012), Vector3((xs[i] + xs[i + 1]) / 2, y, 0), mat)
	return root


## Coins des vis, sur le capot comme sur le boîtier (entretoises) : x, y depuis le centre.
static func corners() -> Array[Vector2]:
	var h := Vector2(FuseBox.SIZE.x, FuseBox.SIZE.y) / 2 - Vector2.ONE * 0.03
	return [Vector2(-h.x, -h.y), Vector2(-h.x, h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y)]


func is_open() -> bool:
	return is_instance_valid(hinge) and hinge.rotation.y > 0.05


func usable() -> bool:
	return box.on() and GameState.screws == 0


func hint() -> String:
	if not box.on():
		return ""
	if GameState.screws > 0:
		return tr("FUSE_COVER_SCREWED")
	return tr("CLOSE_DRAG") if is_open() else tr("OPEN_DRAG")


## Vissé : il vibre et claque ; sinon il suit la vue jusqu'au relâchement.
func grab() -> void:
	if not box.on():
		return
	if GameState.screws > 0:
		_rattle = 0.35
		box.w.sfx.at("click", global_position, -12.0, 0.3)
		return
	if _tween:
		_tween.kill()
	var p := box.w.player
	_yaw = p.rotation.y
	_angle = hinge.rotation.y
	dragging = true


func release() -> void:
	if not dragging:
		return
	dragging = false
	if hinge.rotation.y < CLOSE_AT:
		_close()


func _close() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(hinge, "rotation:y", 0.0, 0.15).set_trans(Tween.TRANS_QUAD)
	_tween.tween_callback(func(): box.w.sfx.at("land", global_position, -18.0, 0.4))


func _process(delta: float) -> void:
	if _rattle > 0.0:
		_rattle -= delta
		hinge.rotation.y = RATTLE * absf(sin(_rattle * 60.0)) * _rattle / 0.35
	if not dragging:
		_swing(delta)
		return
	var p := box.w.player
	var turn := angle_difference(p.rotation.y, _yaw)  # vers la droite : ouvre
	hinge.rotation.y = clampf(_angle + turn * DRAG, 0.0, OPEN)
	if p.cam.global_position.distance_to(global_position) > 2.5:  # parti : il le lâche
		dragging = false


## Cabine en route : ouvert et lâché, il se rabat de lui-même, vite quand il est grand ouvert, lentement à la fin.
func _swing(delta: float) -> void:
	if not box.live or Fuses.fixed() or not box.w.elevator.moving or hinge.rotation.y <= 0.0 or (_tween and _tween.is_running()):
		return
	hinge.rotation.y = move_toward(hinge.rotation.y, 0.0, (SWING.x + SWING.y * hinge.rotation.y) * delta)
	if hinge.rotation.y <= 0.0:
		box.w.sfx.at("land", global_position, -18.0, 0.4)
