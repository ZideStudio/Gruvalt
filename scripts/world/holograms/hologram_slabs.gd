class_name HologramSlabs
extends Node3D
## Hauts de blocs sous un hologramme (Hologram) : debout sur un bloc de sa grille qui manque à la nôtre, il volerait ;
## le haut d'un bloc apparaît sous ses pieds en dissolution, son bas s'effaçant en pixels (HologramShader.BODY, cut).
## Un bloc quelconque, sans synchro : roche et pépites fixes, à la couleur de l'hologramme. Une case par bloc foulé :
## celui qu'il quitte s'efface derrière lui. Sa grille : celle de son étage (Net.info : f, p), centrée comme la nôtre ;
## hors d'elle (mobilier), rien. Dans le monde de sa projection (HologramView), comme HologramBot.

const POOL := 3
const SHOW := Vector2(0.6, 0.25)  ## m sous le dessus : effacé à SHOW.x, entier au-dessus de SHOW.y
const LEVEL := 0.12  ## m, écart des pieds au dessus d'un bloc
const NUBS := [[3, 0.3], [3, -0.2], [0, 0.0], [1, 0.0], [4, 0.0], [5, 0.0], [5, 0.0]]  ## [face, décalage sur le dessus]
const REFRESH := 1.0  ## s entre deux lectures de son étage
const NONE := Vector3i(0, -1, 0)

static var _nubs: MultiMesh

var w: MineFloor
var _slabs: Array[Node3D] = []
var _mats: Array[ShaderMaterial] = []
var _cells: Array[Vector3i] = []  ## case de chacun (x, étage du dessus, z de sa grille) ; NONE : libre
var _fades: Array[float] = []
var _on := NONE  ## le bloc sous ses pieds, gardé pendant un saut sur place
var _n := 0  ## taille de sa grille ; 0 : aucune
var _t := 0.0


func setup(world: MineFloor, tint_c: Color, seed: float) -> void:
	w = world
	for i in POOL:
		var mat := HologramShader.body(tint_c, seed + i * 7.0)
		var slab := Node3D.new()
		var rock := MeshInstance3D.new()
		rock.mesh = w.cube(MineFloor.CELL)
		var nubs := MultiMeshInstance3D.new()
		nubs.multimesh = _nubs_mesh(w)
		for g: GeometryInstance3D in [rock, nubs]:
			g.material_override = mat
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			slab.add_child(g)
		slab.visible = false
		add_child(slab)
		_slabs.append(slab)
		_mats.append(mat)
		_cells.append(NONE)
		_fades.append(0.0)


func tint(c: Color) -> void:
	for m in _mats:
		m.set_shader_parameter("tint", c)


## at : ses pieds, dans le repère de notre étage ; dissolve : celle de son corps.
func step(member: int, at: Vector3, p: Pose, dissolve: float, delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = REFRESH
		_n = _grid_of(member)
	var want := _standing(at, p)
	if want != NONE and _ours(want):
		want = NONE
	if want != NONE and not want in _cells:
		var free := _fades.find(_fades.min())  # libre, ou le plus effacé
		_cells[free] = want
		_fades[free] = 0.0
	for i in POOL:
		_fades[i] = move_toward(_fades[i], 1.0 if want != NONE and _cells[i] == want else 0.0, delta / Hologram.FADE)
		if _fades[i] <= 0.0:
			_cells[i] = NONE
		var slab := _slabs[i]
		slab.visible = _cells[i] != NONE and dissolve > 0.001
		if not slab.visible:
			continue
		var top := w.level.global_transform * _center(_cells[i])
		slab.global_transform = Transform3D(w.level.global_basis, top - w.level.global_basis.y * MineFloor.CELL / 2)
		_mats[i].set_shader_parameter("presence", dissolve * _fades[i])
		_mats[i].set_shader_parameter("cut", Vector2(top.y - SHOW.x, top.y - SHOW.y))


## Plus grand écart (m, à plat) de ses pieds (global) au bord d'un haut de bloc montré : le carré de la projection
## doit le couvrir.
func reach(feet: Vector3) -> float:
	var far := 0.0
	for slab in _slabs:
		if slab.visible:
			var d := slab.global_position - feet
			far = maxf(far, Vector2(d.x, d.z).length() + MineFloor.CELL * 0.75)
	return far


## Le bloc de sa grille sous ses pieds : posé sur son dessus, puis tant qu'il reste au-dessus (saut sur place).
func _standing(at: Vector3, p: Pose) -> Vector3i:
	if _n <= 0 or p.riding or p.in_cabin:
		_on = NONE
		return NONE
	var gx := roundi(at.x / MineFloor.CELL + (_n - 1) / 2.0)
	var gz := roundi(at.z / MineFloor.CELL + (_n - 1) / 2.0)
	var k := roundi(at.y / MineFloor.CELL)
	if gx < 0 or gz < 0 or gx >= _n or gz >= _n:
		_on = NONE
	elif p.on_floor and k >= 1 and absf(at.y - k * MineFloor.CELL) < LEVEL:
		_on = Vector3i(gx, k, gz)
	elif _on != NONE and (_on.x != gx or _on.z != gz or at.y < _on.y * MineFloor.CELL - LEVEL):
		_on = NONE
	return _on


## Notre grille a déjà ce bloc (même case, même étage).
func _ours(c: Vector3i) -> bool:
	var b := w.blocks
	if b == null or b.field == null or is_instance_valid(w.outdoors):
		return false
	var at := _center(c)
	var n := b.field.size
	var x := at.x / MineFloor.CELL + (n - 1) / 2.0
	var z := at.z / MineFloor.CELL + (n - 1) / 2.0
	var gx := roundi(x)
	var gz := roundi(z)
	if absf(x - gx) > 0.25 or absf(z - gz) > 0.25 or gx < 0 or gz < 0 or gx >= n or gz >= n:
		return false
	var cell: Array = b.field.cells[gz * n + gx]
	return c.y - 1 < cell.size() and cell[c.y - 1] != null


## Milieu du dessus du bloc c, dans le repère de l'étage.
func _center(c: Vector3i) -> Vector3:
	return Vector3((c.x - (_n - 1) / 2.0) * MineFloor.CELL, c.y * MineFloor.CELL, (c.z - (_n - 1) / 2.0) * MineFloor.CELL)


## Taille de la grille de son étage (celle du dessous sur un boss, comme MineFloor) ; id 0 (test) : la nôtre.
func _grid_of(member: int) -> int:
	if member == 0:
		return w.blocks.field.size if w.blocks != null and w.blocks.field != null else 0
	var info := Net.info(member)
	var f := int(info.get("f", 0))
	if f >= 0:
		return 0
	var out := [0]
	Economy.within(int(info.get("p", 1)), func() -> void:
		out[0] = Economy.grid_size(f - 1 if Economy.is_boss(f) else f))
	return out[0]


## Pépites fixes, en dur (pas de synchro du minerai) : sur le dessus et le haut des côtés, tournées au hasard une fois.
static func _nubs_mesh(world: MineFloor) -> MultiMesh:
	if _nubs != null:
		return _nubs
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_nubs = MultiMesh.new()
	_nubs.transform_format = MultiMesh.TRANSFORM_3D
	_nubs.mesh = world.cube(MineFloor.NUB)
	_nubs.instance_count = NUBS.size()
	var half := MineFloor.CELL / 2
	for k in NUBS.size():
		var face: int = NUBS[k][0]
		var axis := floori(face / 2.0)
		var pos := Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0.2, 0.42), rng.randf_range(-0.35, 0.35)) * MineFloor.CELL
		pos[axis] = (half - rng.randf() * MineFloor.NUB * 0.4) * (1.0 if face % 2 == 1 else -1.0)
		if axis == 1:
			pos.x = NUBS[k][1] * MineFloor.CELL
		var tilt := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
		_nubs.set_instance_transform(k, Transform3D(tilt, pos))
	return _nubs
