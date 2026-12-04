class_name SpectateFrags
extends RefCounted
## Pépites d'un joueur regardé (SpectateView, Wire.FRAGS) : une MultiMesh au matériau des vraies (aplat toon, couleur
## par instance), une place par Fragment.slot. Chaque position reçue porte son heure (NetClock) : la pépite glisse
## entre les deux qui encadrent l'heure montrée, et roule dans le sens de sa course (rien de plus sur le réseau ; pas
## celles qu'il tient, près de ses yeux) ;
## nouvelle, elle grossit en POP s ; partie (Wire.GONE), elle rétrécit sur place en FADE s. Seules les pépites en
## mouvement ou qui s'animent sont retouchées à chaque image.

const POP := 0.12
const FADE := 0.15
const HELD := 1.3  ## m des yeux : pépite tenue (gants), qui ne roule pas

var mmi := MultiMeshInstance3D.new()
var _clock: NetClock
var _mat := PackedInt32Array()  ## indice de matériau, -1 : place libre
var _a := PackedVector3Array()  ## position d'avant et son heure
var _ta := PackedFloat64Array()
var _b := PackedVector3Array()  ## dernière position reçue et son heure
var _tb := PackedFloat64Array()
var _drawn := PackedVector3Array()  ## position montrée à l'image d'avant (roulement)
var _gone := PackedFloat64Array()  ## heure de départ, INF : toujours là
var _size := PackedFloat32Array()
var _turn: Array[Basis] = []
var _live := {}  ## places à retoucher chaque image
var _top := 0  ## plus haute place servie + 1 (instances dessinées)
var _epoch := 0  ## de l'horloge : repartie, les heures gardées ne valent plus


func _init(w: MineFloor, clock: NetClock) -> void:
	_clock = clock
	var cap := Wire.frag_cap()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = w.cube(Fragment.SIZE)
	mm.instance_count = cap
	mm.visible_instance_count = 0
	var mat: StandardMaterial3D = w.material(Color.WHITE).duplicate()
	mat.vertex_color_use_as_albedo = true
	mmi.multimesh = mm
	mmi.material_override = mat
	for arr in [_mat, _a, _b, _drawn, _ta, _tb, _gone, _size]:
		arr.resize(cap)
	_mat.fill(-1)
	_gone.fill(INF)
	_turn.resize(cap)
	_turn.fill(Basis())


## Un message FRAGS reçu.
func apply(fr: Dictionary) -> void:
	var u := _clock.stamp(int(fr.seq))
	if _clock.epoch != _epoch:  # long silence (boss, épreuve) : chaque pépite repart de là où elle est montrée
		_epoch = _clock.epoch
		_a = _drawn.duplicate()
		_b = _drawn.duplicate()
		_ta.fill(u - 1.0)
		_tb.fill(u - 1.0)
	var mats := Wire.materials()
	var mm := mmi.multimesh
	for it in fr.items:
		var i: int = it[0]
		if it[2] == Wire.GONE:
			if _mat[i] >= 0 and _gone[i] == INF:
				_gone[i] = u
				_live[i] = true
			continue
		if _mat[i] < 0 or _gone[i] != INF:  # nouvelle (ou revenue) : elle naît là
			_a[i] = it[1]
			_b[i] = it[1]
			_drawn[i] = it[1]
			_ta[i] = u
			_tb[i] = u
			_gone[i] = INF
			_size[i] = 0.0
			_turn[i] = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU)
			_top = maxi(_top, i + 1)
			mm.visible_instance_count = _top
		elif u > _tb[i]:
			_a[i] = _b[i]
			_ta[i] = _tb[i]
			_b[i] = it[1]
			_tb[i] = u
		else:
			continue  # plus ancienne que la dernière
		if _mat[i] != it[2]:
			_mat[i] = it[2]
			mm.set_instance_color(i, Economy.color(mats[it[2]]))
		_live[i] = true


## Chaque image ; eye : ses yeux, dans le repère de sa salle (pépites tenues).
func step(delta: float, eye: Vector3) -> void:
	var t := _clock.play()
	var mm := mmi.multimesh
	for i in _live.keys():
		if _gone[i] != INF and t >= _gone[i]:
			var k := 1.0 - (t - _gone[i]) / FADE
			if k <= 0.0:
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), _drawn[i]))
				_mat[i] = -1
				_live.erase(i)
				continue
			mm.set_instance_transform(i, Transform3D(_turn[i].scaled(Vector3.ONE * k), _drawn[i]))
			continue
		var pos := _b[i]
		if t < _tb[i] and _tb[i] > _ta[i]:
			pos = _a[i].lerp(_b[i], clampf((t - _ta[i]) / (_tb[i] - _ta[i]), 0.0, 1.0))
		var d := pos - _drawn[i]
		var run := Vector2(d.x, d.z).length()
		if run > 0.0005 and run < 1.0 and pos.distance_squared_to(eye) > HELD * HELD:
			_turn[i] = (Basis(Vector3(d.z, 0, -d.x) / run, run / (Fragment.SIZE * 0.5)) * _turn[i]).orthonormalized()
		_drawn[i] = pos
		_size[i] = minf(_size[i] + delta / POP, 1.0)
		var s := 1.0 - pow(1.0 - _size[i], 3.0)
		mm.set_instance_transform(i, Transform3D(_turn[i].scaled(Vector3.ONE * maxf(s, 0.0001)), pos))
		if t >= _tb[i] and _size[i] >= 1.0 and _gone[i] == INF:
			_live.erase(i)
