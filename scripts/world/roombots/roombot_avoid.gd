class_name RoombotAvoid
extends RefCounted
## Le joueur sur la route d'un Roombot (un par robot) : il anticipe sa trajectoire et le contourne par un côté qu'il
## garde (derrière lui s'il marche), sans demi-tour ; un but à ses pieds (pépite, place, file), il s'arrête à distance et
## attend. Il ne passe plus sous lui : on monte dessus en marchant dessus (RoombotRide.climb). Tant qu'il cède, rien
## ne le croit coincé ni sa pépite hors d'atteinte (RoombotEscape).

const CLEAR := Roombot.RADIUS + 0.75  # écart gardé entre son axe et celui du joueur (m)
const HORIZON := 0.8  # anticipation de la trajectoire du joueur (s)
const ABOVE := Roombot.HEIGHT + 0.5  # joueur plus haut (meuble, bloc) : hors de sa route (m)
const WAIT := 0.5  # en deçà de cette marge, il ralentit jusqu'à s'arrêter devant un but au pied du joueur (m)

var bot: Roombot
var yielding := false  # il cède au joueur cette frame
var _side := 0.0  # côté du contournement, gardé tant qu'il cède


## Direction voulue dir (longueur ≤ 1) en p vers goal, à la vitesse speed : corrigée pour laisser le joueur passer.
func steer(dir: Vector2, p: Vector2, goal: Vector2, speed: float) -> Vector2:
	var was := yielding
	yielding = false
	var pl := bot.w.player
	var rel := pl.global_position - bot.w.level.global_position
	if rel.y > ABOVE or rel.y < -0.5 or bot.fleet.ride.carrier() == bot:
		return dir
	var pp := Vector2(rel.x, rel.z)
	var d := pp - p
	var dist := d.length()
	var n := d / maxf(dist, 0.01)  # vers le joueur
	if goal.distance_to(pp) < CLEAR:  # but à ses pieds : il attend à distance
		var gap := dist - CLEAR - 0.1
		if gap >= WAIT:
			return dir
		yielding = true
		return dir * gap / WAIT if gap > 0.0 else -n * minf(-gap / CLEAR, 1.0)
	var pv := Vector2(pl.velocity.x, pl.velocity.z)
	var rv := pv - dir * speed  # le joueur vu du robot
	var t := 0.0
	if rv.length_squared() > 0.0001:
		t = clampf(-d.dot(rv) / rv.length_squared(), 0.0, HORIZON)
	var miss := (d + rv * t).length()
	if miss >= CLEAR:
		return dir
	yielding = true
	var tan := Vector2(-n.y, n.x)
	if not was or _side == 0.0:
		var s := -tan.dot(pv) if pv.length() > 0.5 else tan.dot(dir)
		_side = 1.0 if s >= 0.0 else -1.0
	var k := (CLEAR - miss) / CLEAR * clampf(1.0 - t / HORIZON, 0.3, 1.0)
	var out := dir - n * maxf(dir.dot(n), 0.0) * k + tan * _side * k * 1.2
	if dist < CLEAR:
		out -= n * (CLEAR - dist) / CLEAR * 1.5
	return out.limit_length(1.0)
