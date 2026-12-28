class_name SpectateFx
extends RefCounted
## Effets de la vue d'un joueur regardé (SpectateView), tirés de ce qui arrive déjà (rien de plus sur le réseau) :
## poussière d'un coup ou d'un bloc cassé (POOL émetteurs réutilisés, réglés comme MineFloor.dust) ; ses sons, bas,
## placés sur notre grand écran (Sfx) : coups de pioche dans l'ordre, blocs cassés. Muets si l'image ne se voit pas.

const POOL := 4
const DB := -12.0  ## sons de sa salle, sous les nôtres

var audible := false
var _w: MineFloor
var _board: Node3D
var _bursts: Array[CPUParticles3D] = []
var _next := 0


func _init(w: MineFloor, board: Node3D, parent: Node3D) -> void:
	_w = w
	_board = board
	for k in POOL:
		var p := CPUParticles3D.new()
		p.mesh = w.cube(0.05)
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 1.0
		p.amount = 10
		p.lifetime = 0.6
		p.direction = Vector3.UP
		p.spread = 70
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 3.0
		parent.add_child(p)
		_bursts.append(p)


## Coup reçu par un bloc (usure : coups bornés, Wire), en pos (repère de sa salle).
func hit(pos: Vector3, wear: int) -> void:
	_dust(pos, MineFloor.GREY)
	if audible:
		_w.sfx.at("hit_%d" % clampi(roundi(wear / 32.0), 1, Sfx.HITS), _board.global_position, DB, 0.03, 0.0, AudioBuses.PLAYERS)


## Bloc cassé en pos, de la couleur de son minerai.
func broke(pos: Vector3, c: Color) -> void:
	_dust(pos, c)
	if audible:
		_w.sfx.at("break", _board.global_position, DB - 4.0, 0.08, 0.0, AudioBuses.PLAYERS)


func _dust(pos: Vector3, c: Color) -> void:
	var p := _bursts[_next]
	_next = (_next + 1) % POOL
	p.position = pos
	p.material_override = _w.material(c)
	p.restart()
