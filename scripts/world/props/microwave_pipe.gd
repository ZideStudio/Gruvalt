class_name MicrowavePipe
extends Node3D
## Tuyau du micro-ondes (Microwave), du plafond à son toit : tronçons carrés reliés par des bagues. La livraison y
## descend en bosse (drop), comme ce qu'avale le collecteur remonte son conduit (CollectorPipe), par paliers d'un pixel
## de bloc. Origine = sur le toit, à l'aplomb de l'assiette.

const SECTION := 0.14
const COLLAR := 0.18
const SEG := 0.3  # longueur visée d'un tronçon
const BUMP := 0.6  # ampleur de la bosse (fraction de la section)
const HALF := 0.2  # sa demi-longueur (m)

var _parts: Array = []  # [maillage, hauteur de son milieu]
var _len := 0.0
var _front := 0.0  # hauteur du milieu de la bosse
var _speed := 0.0
var _done := Callable()


func build(length: float, mat: Material, trim: Material) -> void:
	_len = length
	var n := maxi(roundi(length / SEG), 1)
	var seg := length / n
	for i in n:
		_add(Vector3(SECTION, seg, SECTION), (i + 0.5) * seg, mat)
		if i > 0:
			_add(Vector3(COLLAR, 0.035, COLLAR), i * seg, trim)
	set_process(false)


func _add(size: Vector3, y: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position.y = y
	add_child(mi)
	_parts.append([mi, y])


## La bosse descend du plafond jusqu'au toit en time s ; done une fois entrée.
func drop(time: float, done: Callable) -> void:
	_front = _len + HALF
	_speed = (_len + 2.0 * HALF) / time
	_done = done
	set_process(true)


func _process(delta: float) -> void:
	_front -= _speed * delta
	var step := MineFloor.CELL / ArtStyle.ROCK_PIXELS / SECTION  # un pixel de bloc de plus en largeur
	for p in _parts:
		var b := snappedf(BUMP * clampf(1.0 - absf(p[1] - _front) / HALF, 0.0, 1.0), step)
		p[0].scale = Vector3(1.0 + b, 1.0, 1.0 + b)
	if _front < -HALF:
		set_process(false)
		if _done.is_valid():
			_done.call()
