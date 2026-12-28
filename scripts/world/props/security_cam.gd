class_name SecurityCam
extends Node3D
## Caméra de surveillance murale (SecurityCams) : allumée, sa tête suit le joueur du regard, un peu en retard,
## voyant rouge qui clignote ; éteinte, elle pique du nez. Repère : -z vers la salle, mur en z = 0.

const REST := Vector2(0.0, -0.75)  # lacet, tangage de la tête éteinte
const PITCH := Vector2(-1.35, 0.35)  # tangage permis
const FOLLOW := 3.0  # vitesse de suivi : un moteur, pas un regard
const BLINK := 1.2  # période du voyant (s)
const RED := Color(1.0, 0.08, 0.05)

var reach := 1.5  # lacet permis de part et d'autre de -z (moins dans un coin)
var on := false
var jammed := false  # anomalie (AnomalyTrial) : tournée vers le mur, éteinte, plus rien ne la réveille
var facing := Vector3.ZERO  # sur l'extracteur : normale de sa face (repère de son parent) ; nul : voit toute la salle
var _w: MineFloor
var _pan := Node3D.new()
var _tilt := Node3D.new()
var _led: MeshInstance3D
var _lit := true
var _look := Vector2.ZERO
var _blink := 0.0


## plate : platine vissée au mur ; sans (coin de la cabine), le bras s'enfonce jusqu'au coin, back plus loin.
func setup(w: MineFloor, plate := true, back := 0.0) -> void:
	_w = w
	var frame := w.material(Color(0.24, 0.24, 0.26))
	var shell := w.material(Color(0.82, 0.81, 0.77))
	if plate:
		_part(self, Vector3(0.2, 0.26, 0.04), Vector3(0, 0, -0.02), frame)  # platine vissée au mur
	var tail := -0.025 if plate else back
	_part(self, Vector3(0.05, 0.05, 0.295 + tail), Vector3(0, 0, (tail - 0.295) / 2), frame)  # bras
	_part(self, Vector3(0.035, 0.07, 0.035), Vector3(0, -0.045, -0.3), frame)  # pivot
	_pan.position = Vector3(0, -0.08, -0.3)
	add_child(_pan)
	_pan.add_child(_tilt)
	_part(_tilt, Vector3(0.15, 0.13, 0.36), Vector3(0, -0.075, -0.1), shell)  # boîtier
	_part(_tilt, Vector3(0.19, 0.018, 0.42), Vector3(0, 0.0, -0.13), shell)  # visière
	_disc(0.052, 0.03, -0.285, w.material(Color(0.07, 0.07, 0.08)))  # bague de l'objectif
	_disc(0.036, 0.012, -0.302, w.material(Color(0.05, 0.08, 0.14)))  # verre
	_led = _part(_tilt, Vector3(0.022, 0.022, 0.012), Vector3(0.058, -0.03, -0.284), null)
	_light(false)
	_look = REST
	_turn(REST, 0.0, 0.0)


## Accessoire posé sur la tête (bonnet du skin de Noël : RoomSkin), retiré quand le skin change.
func wear(n: Node3D) -> void:
	n.add_to_group(RoomSkin.EXTRA)
	_tilt.add_child(n)


## Allumée : la tête vise target (position globale), dans ses butées.
func follow(target: Vector3, delta: float) -> void:
	if not on:
		on = true
		_blink = 0.0
	_blink += delta
	_light(fmod(_blink, BLINK) < BLINK * 0.7)
	var d := to_local(target) - _pan.position
	var yaw := clampf(atan2(-d.x, -d.z), -reach, reach)
	var pitch := clampf(atan2(d.y, Vector2(d.x, d.z).length()), PITCH.x, PITCH.y)
	_turn(Vector2(yaw, pitch), FOLLOW, delta)


## Voit at (global) : sur l'extracteur, seulement devant sa face, et pas si bas que sa tête ne s'y penche pas (sous
## l'extracteur, ou tout près) ; au mur, toute la salle.
func sees(at: Vector3) -> bool:
	if facing == Vector3.ZERO:
		return true
	var d := at - lens()
	return d.dot(get_parent_node_3d().global_basis * facing) > 0.3 and atan2(-d.y, Vector2(d.x, d.z).length()) < -PITCH.x


## Objectif, en global : d'où partent les faisceaux d'un hologramme (HologramBeams).
func lens() -> Vector3:
	return _tilt.to_global(Vector3(0, -0.08, -0.31))


## Anomalie : tête tournée vers le mur, voyant éteint ; stuck faux : rendue (elle reprend d'elle-même).
func jam(stuck: bool) -> void:
	jammed = stuck
	on = false
	_light(false)
	if stuck:
		_look = Vector2(reach, PITCH.y)
		_pan.rotation.y = _look.x
		_tilt.rotation.x = _look.y


## Éteinte : voyant noir, la tête retombe doucement.
func rest(delta: float) -> void:
	if on:
		on = false
		_light(false)
	if _look != REST:
		_turn(REST, FOLLOW * 0.5, delta)


func _turn(want: Vector2, speed: float, delta: float) -> void:
	_look = _look.lerp(want, 1.0 - exp(-speed * delta))
	if _look.distance_squared_to(want) < 1e-6:
		_look = want
	_pan.rotation.y = _look.x
	_tilt.rotation.x = _look.y


func _light(lit: bool) -> void:
	if lit != _lit:
		_lit = lit
		_led.material_override = _w.material(RED, true) if lit else _w.material(RED.darkened(0.8))


func _part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Disque de l'objectif, face à -z, au milieu de la face avant du boîtier.
func _disc(radius: float, depth: float, z: float, mat: Material) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = depth
	cm.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = Vector3(0, -0.08, z)
	mi.rotation.x = PI / 2
	_tilt.add_child(mi)
