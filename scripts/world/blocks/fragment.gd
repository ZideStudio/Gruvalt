class_name Fragment
extends RigidBody3D
## Fragment de minerai, réutilisé par le pool plafonné de MineFloor.

const LAYER := 4
const SIZE := 0.16
const GHOST := 0.22  # écrasée : traverse les blocs qui l'écrasent le temps d'en sortir (s)
const FLIGHT := 2.5  # puis rebondissante jusqu'à (s)
const HOP := 4.0  # élan vers le haut quand elle heurte un mur (m/s)

var slot := -1  ## place dans le pool à sa création, stable (le pool se réordonne) : identifiant réseau (Wire.FRAGS)
var mat := ""
var value := 0.0
var active := false
var claimed := 0  # dernière frame physique où l'aspirateur du joueur l'a tirée : le collecteur la lui laisse
var pulled := 0  # dernière frame physique où le collecteur de stockage l'a tirée : le collecteur de vente la lui laisse
var towed := 0  # dernière frame physique où le collecteur de vente l'a tirée (ses sauts de vitesse ne sont pas des chocs)
var last_v := Vector3.ZERO  # vitesse au dernier passage de Sfx (chocs)
var mesh := MeshInstance3D.new()

## Maillage et forme communs à toutes les pépites : le rendu peut les regrouper par matériau.
static var _box: BoxMesh
static var _shape: BoxShape3D
static var _bouncy: PhysicsMaterial
var _flight := 0  # numéro de la dernière projection : les minuteries d'une projection passée ne font rien
var _dir := Vector3.ZERO  # direction de la projection en cours (nulle : aucune)
var _through: Array = []  # blocs tout juste tombés que la projection traverse (exceptions de collision)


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
	active = true
	mesh.material_override = material
	visible = true
	freeze = false
	collision_layer = LAYER
	collision_mask = 1 | LAYER | Roombot.LAYER | Carpet.LAYER
	global_position = pos
	linear_velocity = vel
	last_v = vel
	angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	_calm()


## Écrasée sous un bloc : filée vers les murs, s'y cogne et repart un peu en l'air. Elle garde ses collisions, sauf
## avec les blocs qui viennent de tomber (through), le temps d'en sortir : les blocs déjà là l'arrêtent.
## Le suivi des contacts ne tourne que pendant la projection.
func fling(vel: Vector3, through: Array) -> void:
	_flight += 1
	_dir = Vector3(vel.x, 0, vel.z).normalized()
	for body in through:
		if is_instance_valid(body):
			add_collision_exception_with(body)
			_through.append(body)
	linear_velocity = vel
	gravity_scale = 1.0
	angular_velocity = Vector3(randf_range(-25, 25), randf_range(-25, 25), randf_range(-25, 25))
	physics_material_override = _bouncy
	contact_monitor = true
	var tree := get_tree()
	tree.create_timer(GHOST, false, true).timeout.connect(_solid.bind(_flight))
	tree.create_timer(FLIGHT, false, true).timeout.connect(_end_flight.bind(_flight))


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


## Premier choc qui la renvoie en arrière (un mur, pas le sol qu'elle effleure) : elle s'envole un peu.
func _hit(body: Node) -> void:
	if _dir == Vector3.ZERO or body is Fragment or linear_velocity.dot(_dir) > 0.0:
		return
	_dir = Vector3.ZERO
	linear_velocity.y = maxf(linear_velocity.y, 0.0) + HOP


## Contour blanc : pépite visée par les gants.
func mark(on: bool) -> void:
	mesh.material_overlay = CelShading.hover() if on else null


func deactivate() -> void:
	_calm()
	active = false
	visible = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	position = Vector3(0, -50, 0)

