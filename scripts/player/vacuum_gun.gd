class_name VacuumGun
extends Node3D
## Aspirateur en main (le « pistorateur » à l'écran) : corps ardoise à bande orange, réservoir vitré où l'on voit
## l'inventaire se remplir (une pépite pour chaque dixième de la capacité, à ses couleurs), buse cerclée de laiton
## qui s'évase, voyant vert qui s'allume en aspirant. Clic gauche maintenu : aspire les pépites du cône vers
## l'inventaire ; clic droit : en expulse une tirée au hasard, avec un petit recul. Seul moyen de le vider.

const CONE := 0.8  # cosinus du demi-angle d'aspiration (~37°)
const SLOTS := 10  # pépites visibles dans le réservoir, sac plein
const REST := Vector3(0.3, -0.3, -0.45)

var p: Player
var tank: Array[MeshInstance3D] = []
var nozzle := Node3D.new()
var lamp := StandardMaterial3D.new()
var _sucking := 0.0  # aspiration récente (vibration, voyant)


func build(player: Player) -> void:
	p = player
	var w := p.world
	position = REST
	var slate := w.material(Color(0.2, 0.23, 0.26))
	var brass := w.material(Color(0.8, 0.62, 0.3))
	var metal := w.material(Color(0.68, 0.7, 0.73))
	_box(Vector3(0.13, 0.12, 0.26), Vector3(0, 0, 0.02), slate)
	_box(Vector3(0.136, 0.03, 0.2), Vector3(0, 0.03, 0.02), w.material(Color(0.95, 0.55, 0.12)))
	_box(Vector3(0.05, 0.13, 0.06), Vector3(0, -0.09, 0.09), w.material(Color(0.12, 0.13, 0.15)))  # poignée
	# Réservoir vitré sur le dos, fermé par deux bagues de laiton.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.9, 1.0, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	_tube(0.045, 0.045, 0.17, Vector3(0, 0.1, 0.02), glass, self)
	for z in [-0.065, 0.105]:
		_tube(0.05, 0.05, 0.02, Vector3(0, 0.1, z), brass, self)
	for i in SLOTS:
		var nug := MeshInstance3D.new()
		nug.mesh = w.cube(0.028)
		nug.position = Vector3(randf_range(-0.018, 0.018), 0.085 + randf_range(-0.008, 0.012), -0.05 + i * 0.015)
		nug.rotation = Vector3(randf(), randf(), randf()) * TAU
		nug.visible = false
		add_child(nug)
		tank.append(nug)
	# Buse : tube, bagues, pavillon évasé vers l'avant.
	nozzle.position.z = -0.11
	add_child(nozzle)
	_tube(0.028, 0.028, 0.24, Vector3(0, 0, -0.12), metal, nozzle)
	for z in [-0.05, -0.18]:
		_tube(0.035, 0.035, 0.016, Vector3(0, 0, z), brass, nozzle)
	_tube(0.03, 0.062, 0.07, Vector3(0, 0, -0.27), metal, nozzle)
	lamp.albedo_color = Color(0.2, 0.9, 0.4)
	lamp.emission_enabled = true
	lamp.emission = Color(0.2, 1.0, 0.45)
	var led := MeshInstance3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.011
	dot.height = 0.022
	led.mesh = dot
	led.material_override = lamp
	led.position = Vector3(0.066, 0.0, -0.06)
	add_child(led)
	GameState.items_changed.connect(_fill_tank)
	GameState.money_changed.connect(_fill_tank)  # un achat peut agrandir l'inventaire
	_fill_tank()


func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rounded_box(size)
	mi.position = pos
	mi.material_override = mat
	add_child(mi)


## Cylindre couché le long de z ; back : rayon côté joueur, front : côté buse.
func _tube(back: float, front: float, length: float, pos: Vector3, mat: Material, parent: Node3D) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = back
	cm.bottom_radius = front
	cm.height = length
	cm.radial_segments = 16
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.rotation.x = PI / 2  # haut du cylindre vers +z (le joueur), bas vers la buse
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


## Clic gauche maintenu : attire les pépites du cône, les range dans le sac à bout de buse.
func suck() -> void:
	_sucking = 0.12
	var fwd := -p.cam.global_basis.z
	var tip := p.cam.global_position + fwd * 0.5
	var reach := GameState.value("range")
	var pull := GameState.value("suction")
	for f in p.world.pool:
		if not f.active or f in p.held:
			continue
		var to := tip - f.global_position
		var d := to.length()
		if d < 0.5:
			if GameState.store(f.mat, f.value):
				f.deactivate()
		elif d < reach and fwd.dot(-to / d) > CONE:
			f.linear_velocity = to / d * pull
			f.claimed = Engine.get_physics_frames()  # le collecteur la laisse à l'aspirateur


## Clic droit : expulse une pépite tirée au hasard dans le sac.
func expel() -> void:
	var total := GameState.bag_count()
	if total == 0:
		return
	var r := randi() % total
	var m := ""
	for k in GameState.inventory:
		r -= int(GameState.inventory[k].n)
		if r < 0:
			m = k
			break
	var fwd := -p.cam.global_basis.z
	p.world.spawn_fragment(m, GameState.take(m), p.cam.global_position + fwd * 0.7, fwd * Player.THROW + p.velocity * 0.5)
	position = REST + Vector3(0, 0.01, 0.035)
	create_tween().tween_property(self, "position", REST, 0.12)


func _process(delta: float) -> void:
	_sucking -= delta
	var on := _sucking > 0.0
	nozzle.position.x = randf_range(-0.003, 0.003) if on else 0.0
	lamp.emission_energy_multiplier = 3.0 if on else 0.4


## Réservoir : autant de pépites que de dixièmes de l'inventaire remplis, dans les couleurs de son contenu.
func _fill_tank() -> void:
	var colors: Array[Color] = []
	for m in GameState.order(GameState.inventory):
		for k in GameState.count(m):
			colors.append(Economy.color(m))
	var shown := mini(SLOTS, ceili(SLOTS * float(colors.size()) / maxi(GameState.bag_capacity(), 1)))
	for i in SLOTS:
		tank[i].visible = i < shown
		if i < shown:
			tank[i].material_override = p.world.material(colors[floori(float(i) / shown * colors.size())])
