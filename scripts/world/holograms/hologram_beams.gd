class_name HologramBeams
extends Node3D
## Faisceaux d'un hologramme (Hologram), pour voir d'où il est projeté : de l'objectif de la caméra la plus proche
## (SecurityCam.lens) vers sa tête, son buste, ses mains et ses pieds, des pavés très fins et pâles étirés à chaque
## image. Toujours liés à leur hologramme ; seule leur opacité change, en fondu (Hologram.beam). Repère global (top_level).

const THICK := 0.011  ## m

var _rays: Array[MeshInstance3D] = []
var _mat: ShaderMaterial


func setup(tint_c: Color, seed: float) -> void:
	top_level = true
	_mat = HologramShader.beam(tint_c, seed)
	for i in 6:
		var m := MeshInstance3D.new()
		m.mesh = Shapes.box(Vector3.ONE)
		m.material_override = _mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_rays.append(m)
	visible = false


func tint(c: Color) -> void:
	_mat.set_shader_parameter("tint", c)


## lens : objectif ; points : arrivées (HologramRig.points).
func draw(lens: Vector3, points: Array[Vector3], strength: float) -> void:
	global_transform = Transform3D.IDENTITY
	_mat.set_shader_parameter("strength", strength)
	for i in _rays.size():
		var to := points[i] - lens
		var length := to.length()
		var r := _rays[i]
		r.visible = length > 0.05
		if not r.visible:
			continue
		var z := to / length
		var x := z.cross(Vector3.UP if absf(z.y) < 0.99 else Vector3.RIGHT).normalized()
		var y := x.cross(z)
		r.transform = Transform3D(Basis(x * THICK, y * THICK, z * length), lens + to / 2.0)  # +z vers le corps
