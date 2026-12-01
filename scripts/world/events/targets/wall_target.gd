class_name WallTarget
extends StaticBody3D
## Cible murale de l'épreuve « touchez les cibles » (TargetsEvent) : disque à anneaux sur un court pied, décollé du mur
## et rétroéclairé (anneau lumineux qui dépasse du disque, lampe derrière lui qui éclaire le mur autour) : rouge, puis
## vert une fois touchée. Solide : les pépites y rebondissent. Repère local : +z sort du mur.

const RADIUS := 0.5
const STANDOFF := 0.2  # écart entre le disque et le mur, où passe la lumière
const REACH := 0.2  # plan, devant le disque, que la pépite doit franchir dans le disque pour le toucher
const RED := Color(1.0, 0.12, 0.06)
const GREEN := Color(0.2, 1.0, 0.35)
const FACE := Color(0.62, 0.61, 0.57)  # blanc cassé, lumineux : on le lit dans la pénombre
const DARK := Color(0.07, 0.07, 0.08)
## Anneaux du disque, du bord au centre : rayon (part de RADIUS), couleur (null : celle de l'état).
const RINGS := [[1.0, FACE], [0.78, DARK], [0.56, FACE], [0.34, DARK], [0.17, null]]

static var _discs := {}  # rayon -> maillage

var lit := false  # touchée
var center := Vector3.ZERO  # centre du disque (coordonnées de l'étage)
var normal := Vector3.BACK  # sort du mur (coordonnées de l'étage)
var _face := Node3D.new()  # le disque et ses anneaux : il bondit quand on le touche
var _halo: MeshInstance3D
var _dot: MeshInstance3D
var _lamp := OmniLight3D.new()


## Cible posée sur le mur en p (coordonnées de l'étage), n sortant du mur ; à peine de biais.
func setup(w: MineFloor, p: Vector3, n: Vector3) -> void:
	normal = n
	center = p + n * STANDOFF
	position = p
	basis = Basis.looking_at(-n)
	rotate_object_local(Vector3.RIGHT, randf_range(-0.05, 0.05))
	rotate_object_local(Vector3.UP, randf_range(-0.05, 0.05))
	var stem := MeshInstance3D.new()
	stem.mesh = Shapes.rounded_box(Vector3(0.14, 0.14, STANDOFF))
	stem.material_override = w.material(DARK)
	stem.position.z = STANDOFF / 2.0
	add_child(stem)
	_halo = _disc(RADIUS + 0.1, STANDOFF - 0.03, w.material(RED, true), self)
	_face.position.z = STANDOFF
	add_child(_face)
	for k in RINGS.size():
		var c = RINGS[k][1]
		var mat := w.material(RED, true) if c == null else w.material(c, c == FACE)
		var mi := _disc(RADIUS * RINGS[k][0], k * 0.006, mat, _face)
		if c == null:
			_dot = mi
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(RADIUS * 2.0, RADIUS * 2.0, 0.04)
	col.shape = box
	col.position.z = STANDOFF
	add_child(col)
	_lamp.light_color = RED
	_lamp.omni_range = 1.8
	_lamp.light_energy = 2.5
	_lamp.light_volumetric_fog_energy = 0.0
	_lamp.position.z = 0.07  # entre le mur et le disque : la lumière déborde autour
	add_child(_lamp)


## Disque de rayon r, à z devant le mur (son axe sur z local).
func _disc(r: float, z: float, mat: Material, parent: Node3D) -> MeshInstance3D:
	if not _discs.has(r):
		var cyl := CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = 0.03
		cyl.radial_segments = 32
		cyl.rings = 1
		_discs[r] = cyl
	var mi := MeshInstance3D.new()
	mi.mesh = _discs[r]
	mi.material_override = mat
	mi.rotation.x = PI / 2.0
	mi.position.z = z
	parent.add_child(mi)
	return mi


## La pépite allée de a à b (coordonnées de l'étage) touche la cible : elle franchit, vers le mur, le plan à REACH
## devant le disque, dans le disque (agrandi d'une demi-pépite).
func struck(a: Vector3, b: Vector3) -> bool:
	var da := (a - center).dot(normal)
	var db := (b - center).dot(normal)
	if da <= REACH or db > REACH:
		return false
	var off := a.lerp(b, (da - REACH) / (da - db)) - center
	off -= normal * off.dot(normal)
	return off.length() <= RADIUS + Fragment.SIZE / 2.0


## Touchée : l'éclairage passe au vert, le disque bondit.
func hit(w: MineFloor) -> void:
	lit = true
	_halo.material_override = w.material(GREEN, true)
	_dot.material_override = w.material(GREEN, true)
	_lamp.light_color = GREEN
	_face.scale = Vector3.ONE * 1.25
	_face.create_tween().tween_property(_face, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
