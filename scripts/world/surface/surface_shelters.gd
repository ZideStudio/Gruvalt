class_name SurfaceShelters
extends RefCounted
## Abris d'ascenseur des salles voisines, au 0 (SurfaceNature) : en rang de part et d'autre du nôtre, sur le même axe et
## au même pas que les salles de la mine (Neighbors : une salle et son mur), tous tournés comme lui : chaque prisonnier
## avait sa gaine et sa sortie. Bâtis comme le nôtre (Surface.housing), portes palières d'acier fermées pour de bon ;
## dans le vrai paysage, rouillées. Sur un socle de béton enfoncé dans le sol ; mêmes places dans les deux mondes.

const EACH := 7  # de chaque côté
const PITCH := MineFloor.ROOM_HALF * 2.0 + 0.5  # pas des salles voisines (Neighbors)
const SILL := 1.8  # avant du seuil de béton (Surface.housing)


static func build(n: SurfaceNature) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SurfaceNature.SEED + 2  # leurs petits défauts, les mêmes dans les deux mondes
	for side in [-1, 1]:
		for k in range(1, EACH + 1):
			await n.tick()
			var x: float = side * k * PITCH
			n.shelters.append(Vector2(x, 0))
			_shelter(n, x, rng)


## Sous un abri voisin ou sur son seuil (à margin m près) : rien n'y pousse, aucune pierre n'y perce.
static func covers(p: Vector3, margin := 0.0) -> bool:
	var k := roundi(p.x / PITCH)
	return k != 0 and absi(k) <= EACH and absf(p.x - k * PITCH) < Elevator.SHAFT_X + 0.9 + margin \
		and p.z > Elevator.CABIN_Z - Elevator.HALF.z - 0.6 - margin and p.z < SILL + 0.4 + margin


static func _shelter(n: SurfaceNature, x: float, rng: RandomNumberGenerator) -> void:
	var w := n.w
	var half := Elevator.SHAFT_X + 0.5
	var back := Elevator.CABIN_Z - Elevator.HALF.z - 0.3
	var top := -INF  # sol le plus haut sous l'abri : rien ne perce le seuil
	for c: Vector2 in [Vector2(-half, back), Vector2(half, back), Vector2(-half, SILL), Vector2(half, SILL)]:
		top = maxf(top, n.ground(x + c.x, c.y))
	var root := Node3D.new()
	root.position = Vector3(x, top + 0.02, rng.randf_range(-0.04, 0.04))
	root.rotation = Vector3(rng.randf_range(-0.006, 0.006), rng.randf_range(-0.012, 0.012), rng.randf_range(-0.006, 0.006))
	n.root.add_child(root)
	Surface.housing(w, root)
	var dead := not n.alive
	var depth := SILL - back + 0.6
	var parts: Array[Node3D] = []
	parts.append(w.box(root, Vector3(half * 2.0 + 0.6, 2.5, depth), Vector3(0, -1.5, (SILL + back) / 2.0), w.surface("wall", Color(0.24, 0.23, 0.22) if dead else Color(0.3, 0.29, 0.28))))
	var steel := w.surface("door", Color(0.3, 0.18, 0.11) if dead else Color(0.36, 0.37, 0.38))
	var panel := Elevator.LANDING_W / 2.0 - 0.01
	for s in [-1, 1]:  # portes palières, fermées
		parts.append(w.box(root, Vector3(panel, Elevator.DOOR_H, 0.06), Vector3(s * (panel / 2.0 + 0.005), Elevator.DOOR_H / 2.0, -0.12), steel))
	parts.append(w.box(root, Vector3(0.025, Elevator.DOOR_H - 0.05, 0.07), Vector3(0, Elevator.DOOR_H / 2.0, -0.12), w.material(Color(0.03, 0.03, 0.03))))
	parts.append(w.box(root, Vector3(0.22, 0.1, 0.1), Vector3(0, Elevator.DOOR_H + 0.3, 0.03), w.material(Color(0.3, 0.06, 0.04))))  # voyant éteint
	if dead:  # coulure de rouille sous le voyant
		parts.append(w.box(root, Vector3(0.12, 0.7, 0.01), Vector3(rng.randf_range(-0.3, 0.3), Elevator.DOOR_H - 0.3, -0.085), w.material(Color(0.25, 0.12, 0.06))))
	else:
		rng.randf()  # même tirage dans les deux mondes
	for part in parts:
		for v in part.find_children("*", "VisualInstance3D", true, false):
			v.layers = Surface.OUTSIDE
	if not dead:  # monde des vitres : on n'y marche pas, rien à charger pour la physique
		for c in root.find_children("*", "CollisionShape3D", true, false):
			c.free()
