class_name Engulf
extends Node3D
## Ce qu'avale une bouche (collecteur, stockage) ne disparaît pas d'un coup : une copie de son allure garde la vitesse
## qu'il avait en entrant et file en deux temps : happée vers le centre de l'ouverture (courbe partie dans le sens de sa
## vitesse), rapetissée à sa mesure, puis droit au fond, où seulement elle noircit jusqu'au noir et s'efface ; done
## ensuite. Le chemin vient de la bouche (throat : entrée, fond, ouverture). La pépite retourne aussitôt au pool, l'outil
## est libéré : rien de physique en route. Un seul nœud du monde (of) les anime tous, sans tween : copies de pépites
## réutilisées, matériaux noircis préparés une fois par couleur.

const STEPS := 6  # paliers de noir
const MIN_SPEED := 2.0  # presque arrêté : il entre quand même à cette vitesse (m/s)
const MAX_TIME := 0.8  # vers l'entrée, au plus (s)
const DEEP_TIME := 0.18  # dans la bouche, au moins : le temps de voir le noir venir (s)
const END_SCALE := 0.5  # au fond, part de sa taille à l'entrée
const BLACK_AT := 0.85  # part du trajet dans la bouche où il est tout noir
const FIT := 0.8  # un outil passe l'ouverture à cette part de sa hauteur
const SPARE := 48  # copies de pépites gardées pour resservir


class Run:
	var node: Node3D
	var from: Vector3
	var ctrl: Vector3  # point de contrôle : la courbe part dans le sens de sa vitesse
	var mouth: Vector3  # entrée de la bouche
	var to: Vector3  # fond
	var reach := 0.0  # temps jusqu'à l'entrée (s)
	var deep := 0.0  # temps de l'entrée au fond (s)
	var t := 0.0
	var spin := Vector3.ZERO  # vitesse de rotation à l'entrée (axe × rad/s)
	var basis0: Basis
	var size: Vector3
	var fit := 1.0  # échelle à l'entrée (part de size)
	var meshes: Array
	var ramps: Array  # par maillage : ses matériaux du plus clair au noir, ou null (verre, voyant : effacé à mi-chemin)
	var step := -1
	var done: Callable
	var nugget := false

var w: MineFloor
var _runs: Array[Run] = []
var _spare: Array[MeshInstance3D] = []
var _ramps := {}  # couleur → matériaux noircis


static func of(world: MineFloor) -> Engulf:
	var e := world.get_node_or_null("Engulf") as Engulf
	if e == null:
		e = Engulf.new()
		e.name = "Engulf"
		e.w = world
		world.add_child(e)
	return e


func _ready() -> void:
	set_process(false)
	Settings.changed.connect(func(): _ramps.clear())  # graphismes changés : matériaux refaits


## Pépite déjà comptée, de couleur c (lue à son entrée) : sa copie suit path (Collector.throat).
func fragment(f: Fragment, c: Color, path: Array, done := Callable()) -> void:
	if f.active:  # déjà reprise par le pool (pépite neuve) : rien à montrer
		return
	var mi: MeshInstance3D
	if _spare.is_empty():
		mi = MeshInstance3D.new()
		add_child(mi)
	else:
		mi = _spare.pop_back()
		mi.visible = true
	mi.mesh = f.mesh.mesh
	mi.global_transform = f.mesh.global_transform
	var v := f.linear_velocity
	var spin := f.angular_velocity
	f.deactivate()
	_start(mi, [mi], [_ramp(c)], v, spin, path, 1.0, done).nugget = true


## Outil : son modèle quitte le corps (libéré) et suit path, réduit à la mesure de l'ouverture ; vel : sa vitesse, si
## le corps n'en a plus (vol guidé de la forge).
func item(it: ToolItem, path: Array, done := Callable(), vel := Vector3.INF) -> void:
	if not is_instance_valid(it):
		return
	var model := it.model
	var xf := model.global_transform
	var v := it.linear_velocity if vel == Vector3.INF else vel
	var spin := it.angular_velocity
	var fit := minf(1.0, float(path[2]) * FIT / ToolItem.LENGTH[it.kind])
	it.remove_child(model)
	it.queue_free()
	add_child(model)
	model.global_transform = xf
	var meshes := []
	var ramps := []
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi.material_override as StandardMaterial3D
		meshes.append(mi)
		var plain := m and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not m.emission_enabled
		ramps.append(_ramp(m.albedo_color) if plain else null)
	_start(model, meshes, ramps, v, spin, path, fit, done)


func _ramp(c: Color) -> Array:
	var key := c.to_html()
	if not _ramps.has(key):
		var list := []
		for s in STEPS + 1:
			list.append(w.material(c.lerp(Color.BLACK, float(s) / STEPS)))
		_ramps[key] = list
	return _ramps[key]


func _start(node: Node3D, meshes: Array, ramps: Array, v: Vector3, spin: Vector3, path: Array, fit: float,
		done: Callable) -> Run:
	var r := Run.new()
	r.node = node
	r.from = node.global_position
	r.mouth = path[0]
	r.to = path[1]
	if r.from.distance_to(r.to) <= r.mouth.distance_to(r.to) + 0.02:  # déjà entré : droit au fond
		r.mouth = r.from
	var speed := maxf(v.length(), MIN_SPEED)  # à la vitesse de son entrée
	var d := r.from.distance_to(r.mouth)
	r.ctrl = r.from + v.normalized() * minf(d * 0.4, 0.4) if v.length() > 0.01 else r.from.lerp(r.mouth, 0.5)
	r.reach = minf(d / speed, MAX_TIME)
	r.deep = maxf(r.mouth.distance_to(r.to) / speed, DEEP_TIME)
	r.spin = spin
	r.basis0 = node.global_basis.orthonormalized()
	r.size = node.scale
	r.fit = fit
	r.meshes = meshes
	r.ramps = ramps
	r.done = done
	_runs.append(r)
	set_process(true)
	return r


func _process(delta: float) -> void:
	for i in range(_runs.size() - 1, -1, -1):
		var r := _runs[i]
		if not is_instance_valid(r.node):
			_runs.remove_at(i)
			continue
		r.t += delta
		var u := 0.0  # avancée dans la bouche
		var size: Vector3
		if r.t < r.reach:  # happé vers l'entrée, rapetissé à sa mesure
			var k := r.t / r.reach
			r.node.global_position = r.from.lerp(r.ctrl, k).lerp(r.ctrl.lerp(r.mouth, k), k)
			size = r.size * lerpf(1.0, r.fit, k)
		else:  # droit au fond, en noircissant
			u = minf((r.t - r.reach) / r.deep, 1.0)
			r.node.global_position = r.mouth.lerp(r.to, u)
			size = r.size * r.fit * lerpf(1.0, END_SCALE, u)
		if r.spin.length_squared() > 0.01:
			r.node.global_basis = Basis(r.spin.normalized(), r.spin.length() * r.t) * r.basis0
		r.node.scale = size  # après la base tournée, qui la remettrait à 1
		var step := int(minf(u / BLACK_AT, 1.0) * STEPS)
		if step != r.step:
			r.step = step
			for j in r.meshes.size():
				if r.ramps[j] == null:
					r.meshes[j].visible = step < STEPS / 2
				else:
					r.meshes[j].material_override = r.ramps[j][step]
		if u < 1.0:
			continue
		_runs.remove_at(i)
		if r.nugget and _spare.size() < SPARE:
			r.node.visible = false
			_spare.append(r.node)
		else:
			r.node.queue_free()
		if r.done.is_valid():
			r.done.call()
	if _runs.is_empty():
		set_process(false)
