class_name Fragment
extends RigidBody3D
## Fragment de minerai, réutilisé par le pool plafonné de MineFloor (libre : dans home.free_slots).

const LAYER := 4
const SIZE := 0.16
const GHOST := 0.22  # écrasée : traverse les blocs qui l'écrasent le temps d'en sortir (s)
const FLIGHT := 2.5  # puis rebondissante jusqu'à (s)
const THROWN := 3.0  # lancée à la main, elle l'est encore tout ce temps, vol compris (s)
const HOP := 4.0  # élan vers le haut quand elle heurte un mur (m/s)
const MASK := 1 | LAYER | Roombot.LAYER | Carpet.LAYER  # ce qu'elle heurte, posée ou lancée

static var live := 0  ## pépites en jeu (MineFloor.spawn_fragment : plafond fragment_cap)

var slot := -1  ## place dans le pool (home.pool[slot]), stable : identifiant réseau (Wire.FRAGS)
var home: MineFloor  ## salle de son pool : libre, elle y attend (free_slots)
var born := 0  ## frame physique de sa sortie : les plus anciennes partent d'abord quand le plafond baisse
var serial := 0  ## numéro de sa dernière sortie (FragmentPool : file des plus anciennes)
var mat := ""
var value := 0.0  # valeur totale (toutes les pépites fusionnées)
var count := 1  # pépites fusionnées en elle (fusion de l'aspistolet) : grossit avec
var active := false
var claimed := 0  # dernière frame physique où l'aspirateur du joueur l'a tirée : le collecteur la lui laisse
var pulled := 0  # dernière frame physique où le collecteur de stockage l'a tirée : le collecteur de vente la lui laisse
var towed := 0  # dernière frame physique où le collecteur de vente l'a tirée (ses sauts de vitesse ne sont pas des chocs)
var tossed := -1  # frame physique de son dernier lancer à la main (Gloves.throw) ; -1 : aucun
var last_v := Vector3.ZERO  # vitesse au dernier passage de Sfx (chocs)
var heard := 0  # frame physique de ce dernier passage (Sfx ne suit que les pépites proches du joueur)
var mesh := MeshInstance3D.new()

## Maillage et forme communs à toutes les pépites : le rendu peut les regrouper par matériau.
static var _box: BoxMesh
static var _shape: BoxShape3D
static var _bouncy: PhysicsMaterial
var _flight := 0  # numéro de la dernière projection : les minuteries d'une projection passée ne font rien
var _dir := Vector3.ZERO  # direction de la projection en cours (nulle : aucune)
var _through: Array = []  # blocs tout juste tombés, collecteurs, qu'elle traverse un instant (exceptions de collision)
var _counted := false  # comptée dans live (le collecteur baisse active avant de la rendre)


func _init() -> void:
	mass = 0.3
	continuous_cd = true
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3.ONE * SIZE
		_shape = BoxShape3D.new()
		_shape.size = Vector3.ONE * SIZE
		_bouncy = PhysicsMaterial.new()
		_bouncy.bounce = 0.55
		_bouncy.friction = 0.4
	mesh.mesh = _box
	add_child(mesh)
	var col := CollisionShape3D.new()
	col.shape = _shape
	add_child(col)
	max_contacts_reported = 1
	body_entered.connect(_hit)
	deactivate()


func activate(m: String, v: float, material: Material, pos: Vector3, vel: Vector3) -> void:
	mat = m
	value = v
	count = 1
	tossed = -1
	mesh.scale = Vector3.ONE
	if not _counted:
		_counted = true
		live += 1
	born = Engine.get_physics_frames()
	active = true
	mesh.material_override = material
	visible = true
	freeze = false
	collision_layer = LAYER
	collision_mask = MASK
	continuous_cd = true
	global_position = pos
	linear_velocity = vel
	last_v = vel
	angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	_calm()


## Lancée à la main à l'instant (mission d'adresse : Collector).
func thrown() -> bool:
	return tossed >= 0 and Engine.get_physics_frames() - tossed < THROWN * Engine.physics_ticks_per_second


## Écrasée sous un bloc (BlockFall.crush) : filée vers les murs, s'y cogne et repart un peu en l'air. Elle traverse un
## instant les blocs through (ceux qui viennent de tomber), le temps d'en sortir : les blocs déjà là l'arrêtent. En
## vol, elle ne heurte pas les autres pépites : une dalle en projette des milliers à la fois, le moteur physique ne s'y
## noie pas. Le suivi des contacts ne tourne que pendant la projection.
func fling(vel: Vector3, through: Array) -> void:
	_flight += 1
	_dir = Vector3(vel.x, 0, vel.z).normalized()
	for body in through:
		if is_instance_valid(body):
			add_collision_exception_with(body)
			_through.append(body)
	collision_mask = MASK & ~LAYER
	sleeping = false
	linear_velocity = vel
	gravity_scale = 1.0
	angular_velocity = Vector3(randf_range(-25, 25), randf_range(-25, 25), randf_range(-25, 25))
	physics_material_override = _bouncy
	contact_monitor = true
	var tree := get_tree()
	if not through.is_empty():
		tree.create_timer(GHOST, false, true).timeout.connect(_solid.bind(_flight))
	tree.create_timer(FLIGHT * randf_range(1.0, 1.8), false, true).timeout.connect(_end_flight.bind(_flight))


## Expulsée par l'aspirateur : gravité réduite le temps de couvrir sa portée d'envoi (time), puis normale. Plus la
## portée est grande, moins elle tombe en route.
func glide(g: float, time: float) -> void:
	_flight += 1
	gravity_scale = g
	get_tree().create_timer(time, false, true).timeout.connect(_end_flight.bind(_flight))


## Coincée contre le collecteur qui la tire : elle le traverse (body) le temps d'entrer dans sa gueule.
func slip(body: Node, time: float) -> void:
	if body in _through:
		return
	add_collision_exception_with(body)
	_through.append(body)
	get_tree().create_timer(time, false, true).timeout.connect(_solid.bind(_flight))


func _solid(id: int) -> void:
	if id == _flight:
		_forgive()


func _forgive() -> void:
	for body in _through:
		if is_instance_valid(body):
			remove_collision_exception_with(body)
	_through.clear()


func _end_flight(id: int) -> void:
	if id == _flight:
		_calm()


func _calm() -> void:
	_flight += 1
	_forgive()
	_dir = Vector3.ZERO
	gravity_scale = 1.0
	physics_material_override = null
	contact_monitor = false
	if collision_layer == LAYER:  # tirée par l'aspistolet (tow) : elle garde son masque
		collision_mask = MASK


## Premier choc qui la renvoie en arrière (un mur, pas le sol qu'elle effleure) : elle s'envole un peu.
func _hit(body: Node) -> void:
	if _dir == Vector3.ZERO or body is Fragment or linear_velocity.dot(_dir) > 0.0:
		return
	_dir = Vector3.ZERO
	linear_velocity.y = maxf(linear_velocity.y, 0.0) + HOP


## Taille d'une pépite qui en vaut n : elle grossit de moins en moins (log), une fusion de 36 reste maniable.
static func grown(n: int) -> float:
	return 1.0 + float(Economy.data.fuse_grow) * log(float(maxi(n, 1))) / log(2.0)


## Tirée par l'aspistolet (VacuumStream) : hors de la couche des pépites, elle traverse les autres (un flot qui
## converge ne s'empile pas : le moteur physique ne s'y noie pas) et n'est plus vue des requêtes ni des collecteurs ;
## elle heurte encore le décor, sans balayage continu. Relâchée, elle redevient ordinaire.
func tow(on: bool) -> void:
	if not active:
		return
	collision_layer = 0 if on else LAYER
	collision_mask = (1 | Roombot.LAYER) if on else MASK
	continuous_cd = not on


## Contour blanc : pépite visée par les gants.
func mark(on: bool) -> void:
	mesh.material_overlay = CelShading.hover() if on else null


func deactivate() -> void:
	if _counted:
		_counted = false
		live -= 1
		if home:
			home.free_slots.append(self)
	_calm()
	active = false
	visible = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	position = Vector3(0, -50, 0)

