class_name RockFringes
extends Node
## Franges de la roche des blocs (RockShader) : au bord de chaque face visible, la roche d'un voisin collé déborde sur
## le bloc, ou la sienne sur le voisin, en colonnes de pixels, texture et éclat compris : aucun joint ne reste droit.
## Voisin par une face quand leurs faces se continuent ; par une arête dans un coin rentrant (un bloc plus haut à côté) :
## la frange s'y plie d'une face à l'autre, et celle du voisin par une face, dont l'autre moitié serait cachée,
## s'efface. Un bloc ne compte qu'une fois posé (largage, chute d'une case : BlockFall.airborne). Toute frange avance
## ou recule pixel par pixel ; changer de voisin, c'est reculer puis repartir. Nœud de l'étage : il ne tourne que le
## temps d'une animation.

const GROW := 0.6  # avancée d'une frange, de rien à entière (s)
const SHRINK := 0.3  # recul (s) : pas plus que la chute d'une case (BlockFall.SETTLE), le bloc arrive franges rentrées
const TEXTURES := 1024  # numéros de texture des blocs (Blocks.model), que leurs voisins prolongent
## Voisins par une face (+x, +y, +z, -x, -y, -z), puis par une arête (axes xy, xz, yz ; signes ++, +-, -+, --) :
## l'ordre des paramètres du shader.
const NEAR: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 0, -1),
	Vector3i(1, 1, 0), Vector3i(1, -1, 0), Vector3i(-1, 1, 0), Vector3i(-1, -1, 0),
	Vector3i(1, 0, 1), Vector3i(1, 0, -1), Vector3i(-1, 0, 1), Vector3i(-1, 0, -1),
	Vector3i(0, 1, 1), Vector3i(0, 1, -1), Vector3i(0, -1, 1), Vector3i(0, -1, -1),
]
const FOLD := ["fold_xy", "fold_xz", "fold_yz"]
const TOUCH := ["touch_xy", "touch_xz", "touch_yz"]

var b: Blocks
var _moving := {}  # roche (MeshInstance3D) -> Fringe dont une frange bouge encore


## Franges d'un bloc, par voisin (NEAR) : écart d'éclat et texture affichés, avancée (0 à 1), écart et texture du
## voisin posé, sa présence ; repère du bruit affiché, et celui de sa place, pris une fois toutes ses franges rentrées.
class Fringe:
	var shown := PackedFloat64Array()
	var shown_tex := PackedInt32Array()
	var reach := PackedFloat32Array()
	var goal := PackedFloat64Array()
	var goal_tex := PackedInt32Array()
	var here := PackedByteArray()
	var anchor := Vector3.INF
	var spot := Vector3.ZERO

	func _init() -> void:
		shown.resize(18)
		shown_tex.resize(18)
		reach.resize(18)
		goal.resize(18)
		goal_tex.resize(18)
		here.resize(18)


func _init(blocks: Blocks) -> void:
	b = blocks
	set_process(false)


## Voisins posés de chaque bloc posé, d'après la grille : à refaire dès qu'elle change et quand un bloc se pose ;
## around : seulement autour de cette cellule (3 × 3), là où un bloc vient de casser ou de se poser (845 blocs en
## phase 3 : tout refaire à chaque coup se sentirait). Un bloc enfermé de toutes parts (voisins posés sur ses faces,
## sol ou bloc dessous) n'est jamais vu : ni rendu, ni ombre.
func blend(around := -1) -> void:
	for i in _cells(around):
		if b.views[i] is not Array:
			continue
		for s in b.views[i].size():
			var body = b.views[i][s]
			if not is_instance_valid(body):
				continue
			var rock: MeshInstance3D = body.get_meta("rock")
			if not rock.has_meta("fringe"):
				rock.set_meta("fringe", Fringe.new())
			var f: Fringe = rock.get_meta("fringe")
			var placed := _placed(body)
			var changed := false
			if placed:
				var spot: Vector3 = b.cell_center(i) + Vector3.UP * (s + 0.5) * MineFloor.CELL + b.veins
				changed = spot != f.spot
				f.spot = spot
			var own: float = body.get_meta("shade")
			for k in NEAR.size():
				var other: Node3D = _at(i, s, NEAR[k]) if placed else null
				var here := 1 if other else 0
				var goal: float = other.get_meta("shade") - own if other else 0.0
				var tex: int = other.get_meta("tex") if other else 0
				changed = changed or here != f.here[k] or goal != f.goal[k] or tex != f.goal_tex[k]
				f.here[k] = here
				f.goal[k] = goal
				f.goal_tex[k] = tex
			if changed:
				_moving[rock] = f
			rock.get_parent().visible = not (placed and f.here[0] + f.here[1] + f.here[2] + f.here[3] + f.here[5] == 5 \
				and (s == 0 or f.here[4] == 1))
	set_process(not _moving.is_empty())


## Cellules à revoir : toutes, ou le carré 3 × 3 autour de around.
func _cells(around: int) -> Array:
	if around < 0:
		return range(b.views.size())
	var n := b.field.size
	var out := []
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var x: int = around % n + dx
			var z: int = floori(float(around) / n) + dz
			if x >= 0 and x < n and z >= 0 and z < n:
				out.append(z * n + x)
	return out


## Bloc posé à l'écart d de la cellule i, couche s (null hors de la grille, s'il n'y en a pas ou s'il tombe encore).
func _at(i: int, s: int, d: Vector3i) -> Node3D:
	var n := b.field.size
	var x := i % n + d.x
	var z := floori(float(i) / n) + d.z
	var t := s + d.y
	if x < 0 or x >= n or z < 0 or z >= n or t < 0:
		return null
	var stack = b.views[z * n + x]
	if stack is not Array or t >= stack.size() or not is_instance_valid(stack[t]) or not _placed(stack[t]):
		return null
	return stack[t]


## Posé : ni largué, ni en chute d'une case (BlockFall.airborne).
static func _placed(body: Object) -> bool:
	return int(body.get_meta("airborne", 0)) <= 0


func _process(delta: float) -> void:
	for rock in _moving.keys():
		if not is_instance_valid(rock) or _step(rock, _moving[rock], delta):
			_moving.erase(rock)
	set_process(not _moving.is_empty())


## Une image de l'animation des franges d'un bloc ; vrai quand plus rien n'y bouge.
func _step(rock: MeshInstance3D, f: Fringe, delta: float) -> bool:
	var still := true
	var tucked := true  # toutes ses franges rentrées
	for k in NEAR.size():
		if _wanted(f, k):
			f.reach[k] = minf(f.reach[k] + delta / GROW, 1.0)
		else:
			f.reach[k] = maxf(f.reach[k] - delta / SHRINK, 0.0)
			if f.reach[k] == 0.0:  # rentrée : elle repartira avec la roche du nouveau voisin
				f.shown[k] = f.goal[k]
				f.shown_tex[k] = f.goal_tex[k]
		still = still and f.reach[k] == (1.0 if _wanted(f, k) else 0.0)
		tucked = tucked and f.reach[k] == 0.0
	if f.anchor != f.spot and tucked:  # posé ailleurs : son bruit change, franges rentrées
		f.anchor = f.spot
		rock.set_instance_shader_parameter("anchor", f.spot)
		still = false
	_push(rock, f)
	return still


## La frange k doit avancer : voisin posé, bloc à sa place, avec la roche de ce voisin.
static func _wanted(f: Fringe, k: int) -> bool:
	return f.here[k] == 1 and f.anchor == f.spot and f.shown[k] == f.goal[k] and f.shown_tex[k] == f.goal_tex[k]


## Franges d'un bloc vers son shader : texture et écart d'éclat de chaque voisin en un nombre (RockShader).
func _push(rock: MeshInstance3D, f: Fringe) -> void:
	var v := PackedFloat32Array()
	v.resize(NEAR.size())
	for k in NEAR.size():
		v[k] = f.shown_tex[k] + 0.5 + 0.4 * clampf(f.shown[k], -1.0, 1.0)
	var r := f.reach
	rock.set_instance_shader_parameter("bleed_pos", Vector3(v[0], v[1], v[2]))
	rock.set_instance_shader_parameter("bleed_neg", Vector3(v[3], v[4], v[5]))
	rock.set_instance_shader_parameter("reach_pos", Vector3(r[0], r[1], r[2]))
	rock.set_instance_shader_parameter("reach_neg", Vector3(r[3], r[4], r[5]))
	for p in 3:
		var o := 6 + 4 * p
		rock.set_instance_shader_parameter(FOLD[p], Vector4(v[o], v[o + 1], v[o + 2], v[o + 3]))
		rock.set_instance_shader_parameter(TOUCH[p], Vector4(r[o], r[o + 1], r[o + 2], r[o + 3]))
