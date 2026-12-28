class_name Screwdriver
extends Node3D
## Tournevis en main (fin de la phase 2 : pris dans la caisse du boss du -1, Toolbox), pour le tableau électrique de
## la cabine (FuseBox) : il tourne sur lui-même pendant qu'on dévisse (twist). Manche rouge à bandes, virole, tige
## d'acier, lame plate. La pose de la main appartient à ToolDeploy : les gestes passent par _body, son enfant.

const REST := Vector3(0.36, -0.3, -0.48)  # la main dans la vue

var _body := Node3D.new()
var _spin := 0.0  # vitesse de rotation sur son axe (rad/s), le temps qu'on dévisse


func build(w: MineFloor) -> void:
	name = "Screwdriver"
	visible = false
	position = REST
	rotation = Vector3(0.25, 0.35, 0.0)  # pointé vers le réticule, un peu de biais
	add_child(_body)
	var red := w.material(Color(0.78, 0.12, 0.1))
	var band := w.material(Color(0.95, 0.8, 0.15))
	var steel := w.surface("steel", Color(0.7, 0.72, 0.75))
	_part(Vector3(0.042, 0.042, 0.13), Vector3(0, 0, 0.0), red)
	for z in [-0.035, 0.035]:
		_part(Vector3(0.046, 0.046, 0.012), Vector3(0, 0, z), band)
	_part(Vector3(0.03, 0.03, 0.02), Vector3(0, 0, -0.075), steel)  # virole
	_part(Vector3(0.012, 0.012, 0.15), Vector3(0, 0, -0.16), steel)
	_part(Vector3(0.02, 0.005, 0.02), Vector3(0, 0, -0.24), steel)  # lame plate


func _part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(mi)


## Dévissage en cours (speed : rad/s du regard autour de la vis, 0 : arrêt) : la lame suit la vis.
func twist(speed: float) -> void:
	_spin = speed


func _process(delta: float) -> void:
	_body.rotation.z += _spin * delta
