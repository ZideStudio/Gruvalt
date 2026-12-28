class_name CubeMarks
extends Node3D
## Erreurs de « Reproduisez le cube » (CubeTrial), montrées à la fin pendant « ÉCHEC » : un cube fantôme rouge à la
## place de chaque bloc cassé à tort, les blocs qui restaient à casser enveloppés d'orange ; tous clignotent. Dans le
## repère de la structure (CubePlan.at).

const WRONG := Color(1.0, 0.15, 0.1, 0.55)
const MISSED := Color(1.0, 0.55, 0.05, 0.45)
const BLINK := 0.3  # s par alternance

var _t := 0.0
var _mats: Array[StandardMaterial3D] = []


## wrong : cases cassées à tort ; missed : cases du modèle encore debout.
func build(plan: CubePlan, wrong: Array, missed: Array) -> void:
	for k in 2:
		var m := StandardMaterial3D.new()
		m.albedo_color = WRONG if k == 0 else MISSED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats.append(m)
		for c: Vector3i in (wrong if k == 0 else missed):
			var mi := MeshInstance3D.new()
			mi.mesh = Shapes.box(Vector3.ONE * MineFloor.CELL * (0.96 if k == 0 else 1.06))
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = plan.at(c) + Vector3.UP * MineFloor.CELL / 2.0
			add_child(mi)


func _process(delta: float) -> void:
	_t += delta
	var on := fmod(_t, BLINK * 2.0) < BLINK
	for k in _mats.size():
		_mats[k].albedo_color.a = (WRONG if k == 0 else MISSED).a * (1.0 if on else 0.35)
