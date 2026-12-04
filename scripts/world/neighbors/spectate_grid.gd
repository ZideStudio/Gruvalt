class_name SpectateGrid
extends RefCounted
## Grille d'un joueur regardé (SpectateView) : une MultiMesh à places fixes (case × hauteur), une case changée ne
## réécrit que les siennes. Usure (coups reçus) : bloc plus sombre ; coup reçu : il tressaille (on_hit) ; cassé : il
## rétrécit (on_break, pour la poussière) et ceux du dessus descendent d'un cran ; posé : il tombe d'un peu plus haut.
## Seules les places qui s'animent sont retouchées à chaque image.

const STACK := Wire.MAX_STACK
const SHRINK := 0.14  ## s : bloc cassé qui disparaît
const PULSE := 0.12  ## s : tressaillement d'un coup
const DROP := 0.28  ## s : chute d'un bloc posé
const FALL := 2.5  ## m : hauteur d'où tombe un bloc posé
const WEAR := 0.35  ## assombrissement d'un bloc au bord de casser

var mmi: MultiMeshInstance3D
var n := 1
var stacks := []
var on_break := Callable()  ## (position dans sa salle, couleur du minerai)
var on_hit := Callable()  ## (position dans sa salle, usure du bloc : coups bornés, Wire)
var _anims := {}  ## place -> [genre, avancée 0 à 1, [matériau, usure], hauteur de départ]


func _init(w: MineFloor, room: Node3D) -> void:
	mmi = Neighbors.grid_node(w, room)


## Grille entière (Wire.GRID) : rien ne s'anime.
func set_all(size: int, cells: Array) -> void:
	n = size
	stacks = cells.duplicate(true)
	_anims.clear()
	mmi.multimesh.instance_count = n * n * STACK
	for i in mini(n * n, stacks.size()):
		_write_cell(i)


## Une case changée (Wire.GRID_CELL).
func set_cell(i: int, stack: Array) -> void:
	if i >= stacks.size():
		return
	var old: Array = stacks[i]
	stacks[i] = stack
	if stack.size() == old.size() - 1:  # un bloc cassé : le premier qui diffère (ou celui du haut)
		var gone := stack.size()
		for h in stack.size():
			if stack[h][0] != old[h][0]:
				gone = h
				break
		_anims[i * STACK + stack.size()] = ["break", 0.0, old[gone], float(gone)]  # sur la place libérée en haut
		for h in range(gone, stack.size()):  # ceux du dessus descendent d'un cran
			_anims[i * STACK + h] = ["drop", 0.0, stack[h], MineFloor.CELL]
		if on_break.is_valid():
			on_break.call(mmi.position + _at(i, gone), Economy.color(Wire.materials()[old[gone][0]]))
	else:
		for h in stack.size():
			var was: Array = old[h] if h < old.size() else []
			if was.is_empty():
				_anims[i * STACK + h] = ["drop", 0.0, stack[h], FALL]
			elif was[0] == stack[h][0] and stack[h][1] > was[1]:
				_anims[i * STACK + h] = ["pulse", 0.0, stack[h], 0.0]
				if on_hit.is_valid():
					on_hit.call(mmi.position + _at(i, h), int(stack[h][1]))
	_write_cell(i)


## Chaque image : les places qui s'animent ; une animation finie rend sa case telle qu'elle est.
func step(delta: float) -> void:
	for place in _anims.keys():
		var a: Array = _anims[place]
		var span: float = {"break": SHRINK, "pulse": PULSE, "drop": DROP}.get(a[0], 0.0)
		a[1] = minf(a[1] + delta / maxf(span, 0.001), 1.0)
		var i: int = place / STACK
		var h: int = place % STACK
		match a[0]:
			"break":
				var k: float = 1.0 - a[1]
				_put(place, _at(i, int(a[3])), a[2], k * k)
			"pulse":
				_put(place, _at(i, h), a[2], lerpf(0.92, 1.0, a[1]))  # comme un bloc frappé chez nous (Blocks.hit)
			"drop":
				var fall: float = 1.0 - a[1] * a[1]  # chute qui accélère
				_put(place, _at(i, h) + Vector3.UP * a[3] * fall, a[2], 1.0)
		if a[1] >= 1.0:
			_anims.erase(place)
			if i < stacks.size():
				_write_cell(i)


func _write_cell(i: int) -> void:
	var stack: Array = stacks[i]
	for h in STACK:
		if not _anims.has(i * STACK + h):
			_put(i * STACK + h, _at(i, h), stack[h] if h < stack.size() else [], 1.0 if h < stack.size() else 0.0)


## Place d'un bloc : au centre de sa case, à la hauteur h.
func _at(i: int, h: int) -> Vector3:
	return Vector3(i % n - (n - 1) / 2.0, 0.5 + h, floorf(float(i) / n) - (n - 1) / 2.0) * MineFloor.CELL


func _put(place: int, pos: Vector3, block: Array, size: float) -> void:
	var mm := mmi.multimesh
	if place >= mm.instance_count:
		return
	mm.set_instance_transform(place, Transform3D(Basis().scaled(Vector3.ONE * maxf(size, 0.0001)), pos))
	if not block.is_empty():
		var shade: float = ArtStyle.rock_shade(Wire.materials()[block[0]]) * (1.0 - WEAR * block[1] / 255.0)
		mm.set_instance_color(place, Color(shade, shade, shade))

