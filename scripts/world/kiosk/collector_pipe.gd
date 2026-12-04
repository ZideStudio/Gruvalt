class_name CollectorPipe
extends Node3D
## Conduit du collecteur (Collector), du capot au plafond : tronçons carrés reliés par des bagues, brides en bas et en
## haut. Ce qu'il avale y monte en bosse : tronçons et bagues s'élargissent à son passage, par paliers d'un pixel de
## bloc (MineFloor.CELL / ArtStyle.ROCK_PIXELS), plus larges et plus lents pour un outil. Ne tourne que tant qu'une
## bosse monte. Cotes avant la mise à l'échelle du collecteur.

const SECTION := 0.44
const COLLAR := 0.54
const SEG := 0.4  # longueur visée d'un tronçon
const Z := 0.35  # axe du conduit, depuis le mur
const MAX := 6  # bosses à la fois
const BUMP := [0.28, 0.3, 0.9]  # pépite : ampleur (fraction de la section), demi-longueur (m), montée (s)
const WIDE := [0.45, 0.5, 1.3]  # outil

var _parts: Array = []  # [maillage, hauteur de son milieu]
var _fronts: Array = []  # bosses : [hauteur, vitesse, ampleur, demi-longueur]
var _len := 0.0


func setup(c: Collector) -> void:
	var k := c._k
	position = Vector3(0, Collector.H + CollectorModel.CAP, Z) * k
	_len = MineFloor.HEIGHT / k - Collector.H - CollectorModel.CAP
	var hull := CollectorSkins.hull(c.world)
	var trim := CollectorSkins.iron(c.world)
	var flange := Vector3(COLLAR + 0.16, 0.08, COLLAR + 0.16)
	_add(k, flange, 0.04, trim, false)
	var n := maxi(roundi(_len / SEG), 1)
	var seg := _len / n
	for i in n:
		_add(k, Vector3(SECTION, seg, SECTION), (i + 0.5) * seg, hull, true)
		if i > 0:
			_add(k, Vector3(COLLAR, 0.07, COLLAR), i * seg, trim, true)
	_add(k, flange, _len - 0.04, trim, false)
	# Collision du conduit entier, portée par le collecteur (une forme doit être l'enfant direct du corps).
	var shape := BoxShape3D.new()
	shape.size = Vector3(SECTION, _len, SECTION) * k
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = position + Vector3.UP * _len / 2 * k
	c.add_child(col)
	set_process(false)


func _add(k: float, size: Vector3, y: float, mat: Material, swell: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size * k)
	mi.material_override = mat
	mi.position.y = y * k
	add_child(mi)
	if swell:
		_parts.append([mi, y])


## Fait monter n bosses, l'une derrière l'autre (MAX au plus à la fois) ; wide : un outil.
func pulse(n: int, wide := false) -> void:
	var b: Array = WIDE if wide else BUMP
	var speed: float = (_len + b[1] * 2) / b[2]
	for k in mini(n, MAX):
		if _fronts.size() >= MAX:
			_fronts.pop_front()
		_fronts.append([-b[1] - k * 0.15 * speed, speed, b[0], b[1]])
	set_process(true)


func _process(delta: float) -> void:
	var alive := []
	for f in _fronts:
		f[0] += f[1] * delta
		if f[0] < _len + f[3]:
			alive.append(f)
	_fronts = alive
	var step := MineFloor.CELL / ArtStyle.ROCK_PIXELS / SECTION  # un pixel de bloc de plus en largeur
	for p in _parts:
		var b := 0.0
		for f in _fronts:
			b = maxf(b, f[2] * clampf(1.0 - absf(p[1] - f[0]) / f[3], 0.0, 1.0))
		b = snappedf(b, step)
		p[0].scale = Vector3(1.0 + b, 1.0, 1.0 + b)
	if _fronts.is_empty():
		set_process(false)
