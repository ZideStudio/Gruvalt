class_name Gloves
extends RefCounted
## Gants du joueur : les pépites tenues à la main (Player.held), ramassées par paquets jusqu'à la prise des gants,
## agglomérées en boule devant soi, puis lancées d'un bloc.


## Une pépite visée : elle et ses voisines passent dans les mains, jusqu'à la prise des gants ; false si rien n'est pris.
static func collect(p: Player, c: Object) -> bool:
	var first := c as Fragment
	if first == null:
		return false
	var room := int(GameState.value("grab")) - p.held.size()
	var picked := false
	for f in p.world.fragments_near(first.global_position, 0.6):
		if room <= 0:
			break
		if not (f in p.held):
			p.held.append(f)
			room -= 1
			picked = true
	if picked:
		p.world.sfx.at("pick", first.global_position, -6.0, 0.12)
	return picked


## Lance la boule de pépites tenues d'un bloc, avec une légère dispersion.
static func throw(p: Player) -> void:
	for f in p.held:
		var spread := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.25
		f.linear_velocity = (-p.cam.global_basis.z + Vector3.UP * 0.15) * Player.THROW + spread + p.velocity * 0.5
		f.last_v = f.linear_velocity  # un lancer n'est pas un choc
		f.tossed = Engine.get_physics_frames()
	p.held.clear()
	p.cooldown = 0.25


## À chaque frame physique : les pépites tenues s'agglomèrent en boule devant soi (points répartis sur une sphère) ;
## celles qui s'éloignent trop sont lâchées.
static func carry(p: Player) -> void:
	var cam := p.cam
	p.held.assign(p.held.filter(func(f): return f.active and f.global_position.distance_to(cam.global_position) < Player.REACH * 1.5))
	var n := p.held.size()
	var center := cam.global_position - cam.global_basis.z * 1.2
	var radius := 0.1 * pow(n, 1.0 / 3.0) if n > 1 else 0.0
	for k in n:
		var y := 1.0 - 2.0 * (k + 0.5) / n
		var a := k * 2.39996  # angle d'or
		var off := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) * radius
		p.held[k].linear_velocity = (center + cam.global_basis * off - p.held[k].global_position) * 15.0
		p.held[k].angular_velocity *= 0.9
