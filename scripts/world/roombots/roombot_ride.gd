class_name RoombotRide
extends RefCounted
## Le joueur debout sur un Roombot. Un seul robot le porte : celui sous ses pieds le plus proche de son axe, choisi une
## fois par frame physique, avant que les robots ne bougent (le joueur a déjà bougé) ; il le déplace d'autant que
## lui-même, bord compris (le bas arrondi du joueur y tient encore). Les robots ont leur calque (Roombot.LAYER), hors des
## plateformes du joueur : le moteur ne l'entraîne pas en plus, ni dans leurs virages. Un robot sur lequel il marche
## le fait monter dessus (ils le contournent d'eux-mêmes : RoombotAvoid).

const RIM := 0.28  # au-delà du rayon du robot, le bas arrondi du joueur tient encore sur son bord (m)
const STAND := 0.12  # écart toléré entre ses pieds et le dessus du robot (m)
const CLIMB := 0.33  # il monte quand son axe en est à RADIUS + CLIMB, en s'en approchant
const EDGE := 0.1  # monté de biais : ramené au plus à cette distance du bord, où il tient d'aplomb

var fleet: Roombots
var _frame := -1
var _on: Roombot


## Le joueur se tient sur b cette frame.
func on(b: Roombot) -> bool:
	var frame := Engine.get_physics_frames()
	if frame != _frame:
		_frame = frame
		_on = _find()
	return _on == b


## Robot qui porte le joueur à la dernière frame physique, null sinon (sa pose le dit : hologramme).
func carrier() -> Roombot:
	return _on if Engine.get_physics_frames() - _frame <= 1 and is_instance_valid(_on) else null


func _find() -> Roombot:
	var p := fleet.w.player
	if not p.is_on_floor() or p.velocity.y > 0.5:
		return null
	var best: Roombot = null
	var near := Roombot.RADIUS + RIM
	for b in fleet.bots:
		if b.state == Roombot.State.AIR or b.state == Roombot.State.WAIT:
			continue
		var rel := p.global_position - b.global_position
		var d := Vector2(rel.x, rel.z).length()
		if absf(rel.y - Roombot.HEIGHT) < STAND and d < near:
			near = d
			best = b
	return best


## Le robot porteur a bougé de moved : le joueur aussi.
func carry(moved: Vector3) -> void:
	fleet.w.player.global_position += moved
	GameState.journal.record("ride", "", fleet.w.get_physics_process_delta_time())


## Robot b au contact du joueur, qui s'en approche (ou l'inverse) : le joueur monte dessus.
func climb(b: Roombot) -> void:
	var p := fleet.w.player
	var rel := p.global_position - b.global_position
	var flat := Vector2(rel.x, rel.z)
	var d := flat.length()
	if d > Roombot.RADIUS + CLIMB or rel.y < -0.2 or rel.y > Roombot.HEIGHT - 0.05 or p.velocity.y > 0.5:
		return
	if (Vector2(b.velocity.x, b.velocity.z) - Vector2(p.velocity.x, p.velocity.z)).dot(flat) <= 0.1:
		return  # il s'éloigne, ou en descend : rien ne le rattrape
	var at := flat.limit_length(Roombot.RADIUS + EDGE)
	p.global_position = b.global_position + Vector3(at.x, Roombot.HEIGHT + 0.01, at.y)
	p.velocity.y = 0.0
