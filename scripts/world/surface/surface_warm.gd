class_name SurfaceWarm
extends SubViewport
## Préchauffe du 0 (Surface), bâti au départ du -1 : quelques images hors écran, prises devant l'abri (vers le paysage,
## de côté, vers la cabine), et autant du cratère vert des vitres, leur matériau de portail compris. Shaders, pipelines
## et ombres se compilent ainsi pendant la montée, pas à l'arrivée (à-coup, vitres noires, textures qui surgissent).
## Sans monde à lui : il voit celui du jeu.

const VIEWS := [PI, PI - 1.1, PI + 1.1, 0.0]  # lacets de la caméra, une image chacun
const EYE := Vector3(0, 1.6, 1.2)  # devant la porte de l'abri (repère de la surface)

var s: Surface
var _cam := Camera3D.new()
var _k := -1


static func start(surface: Surface) -> void:
	var v := SurfaceWarm.new()
	v.s = surface
	v.size = Vector2i(320, 180)
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	surface.add_child(v)


func _ready() -> void:
	_cam.fov = 90.0
	add_child(_cam)
	_cam.current = true
	var quad := MeshInstance3D.new()  # le portail des vitres, vu une fois
	var q := QuadMesh.new()
	q.size = Vector2(0.4, 0.4)
	quad.mesh = q
	quad.material_override = s._portal
	quad.position = Vector3(0, 0, -1.0)
	_cam.add_child(quad)
	s.warming = true
	s._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _process(_delta: float) -> void:
	_k += 1
	if _k >= VIEWS.size():
		s.warming = false  # la surface reprend la main sur le monde des vitres
		queue_free()
		return
	var t := Transform3D(Basis(Vector3.UP, VIEWS[_k]), EYE)
	_cam.global_transform = s.global_transform * t
	s._cam.transform = t  # même place dans le monde des vitres
