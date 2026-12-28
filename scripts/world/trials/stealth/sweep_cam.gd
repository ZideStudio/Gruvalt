class_name SweepCam
extends Node3D
## Caméra de l'infiltration : une caméra de surveillance (SecurityCam) pendue au plafond, près d'un projecteur
## (GridSpots), qui balaie le sol selon son propre schéma (va-et-vient, cercle, huit, va-et-vient avec pauses), lentement :
## on apprend à les lire. Une lampe rouge sans ombre dans sa tête, un cône de lumière rouge jusqu'au sol, et une tache
## rouge là où elle regarde vraiment (la tête suit avec un temps de retard) : y rester plus de grace secondes, c'est être
## repéré. stare : elle fixe le joueur. Coordonnées de l'étage.

enum Pattern { LINE, CIRCLE, EIGHT, PAUSE }

const LAMP := Color(1.0, 0.12, 0.08)
const ROD := 0.55  # tige, du plafond à la caméra
const MARK := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.1, 0.06);
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float ring = smoothstep(0.86, 0.93, d) * (1.0 - smoothstep(0.96, 1.0, d));
	float fill = (1.0 - smoothstep(0.0, 1.0, d)) * 0.25;
	ALBEDO = tint * (ring * 1.6 + fill) * (0.85 + 0.15 * sin(TIME * 6.0));
}
"""
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.1, 0.06);
void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	ALBEDO = tint * 0.2 * facing * facing * mix(0.4, 1.0, UV.y);
}
"""

static var _mark_mat: ShaderMaterial
static var _beam_mat: ShaderMaterial

var w: MineFloor
var cam := SecurityCam.new()
var pattern := Pattern.LINE
var center := Vector3.ZERO  # milieu du balayage, au sol
var size := 4.0  # demi-longueur ou rayon du balayage (m)
var axis := Vector3.RIGHT  # direction du va-et-vient
var omega := 0.3
var phase := 0.0
var radius := 2.0  # tache au sol
var stare := false
var _spot := SpotLight3D.new()
var _mark := MeshInstance3D.new()
var _beam := MeshInstance3D.new()
var _foot := Vector3.ZERO


## Pendue en at (sous le plafond) ; balaie autour de c, de taille s, selon p, à sweep rad/s environ vu de la caméra.
func setup(world: MineFloor, at: Vector3, p: Pattern, c: Vector3, s: float, r: float, sweep: float,
		rng: RandomNumberGenerator) -> void:
	w = world
	pattern = p
	center = c
	size = s
	radius = r
	phase = rng.randf() * TAU  # au hasard de l'épreuve : le même balayage chez tous (épreuve commune)
	axis = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * PI)
	var speed := sweep * at.distance_to(c)  # vitesse de la tache au sol (m/s)
	omega = speed / s * (0.8 if p == Pattern.EIGHT else 1.0)
	add_child(cam)
	cam.position = at
	cam.look_at(w.level.to_global(Vector3(c.x, 0.0, c.z)), Vector3.UP)
	cam.setup(w, false)
	cam.reach = 1.45
	var rod := MeshInstance3D.new()
	rod.mesh = Shapes.box(Vector3(0.06, ROD, 0.06))
	rod.material_override = w.material(Color(0.24, 0.24, 0.26))
	rod.position = at + Vector3.UP * (ROD / 2.0)
	add_child(rod)
	_spot.light_color = LAMP
	_spot.light_energy = 3.0
	_spot.spot_range = 45.0
	_spot.light_volumetric_fog_energy = 0.0
	_spot.light_cull_mask = MineFloor.ROOM_LIGHTS
	cam._tilt.add_child(_spot)
	_spot.position = Vector3(0, -0.075, -0.3)
	if _mark_mat == null:
		_mark_mat = _material(MARK)
		_beam_mat = _material(BEAM)
	var disc := PlaneMesh.new()  # rayon 1 : mis à l'échelle de la tache (qui peut rétrécir, StealthTrial._place)
	disc.size = Vector2.ONE * 2.0
	_mark.mesh = disc
	_mark.material_override = _mark_mat
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mark)
	var cone := CylinderMesh.new()  # cône de lumière : pointe à la caméra (+y), base à plat sur la tache
	cone.top_radius = 0.03
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 20
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	_beam.mesh = cone
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)


static func _material(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## Point balayé à l'instant t (sol, coordonnées de l'étage).
func target(t: float) -> Vector3:
	var a := omega * t + phase
	var side := axis.cross(Vector3.UP)
	match pattern:
		Pattern.CIRCLE:
			return center + (axis * cos(a) + side * sin(a)) * size
		Pattern.EIGHT:
			return center + axis * sin(a) * size + side * sin(2.0 * a) * size * 0.5
		Pattern.PAUSE:  # va, s'arrête, revient, s'arrête
			var u := fmod(a / PI * 2.0, 4.0)
			var k := smoothstep(0.0, 1.0, u) if u < 1.0 else 1.0 if u < 2.0 else 1.0 - smoothstep(2.0, 3.0, u) if u < 3.0 else 0.0
			return center + axis * (k * 2.0 - 1.0) * size
	return center + axis * sin(a) * size


func step(t: float, delta: float) -> void:
	var aim := w.player.global_position if stare else w.level.to_global(target(t))
	cam.follow(aim, delta)
	var head: Transform3D = cam._tilt.global_transform
	var fwd := -head.basis.z
	var floor_y := w.level.global_position.y
	var hit := head.origin + fwd * (head.origin.y - floor_y) / maxf(-fwd.y, 0.05)
	_foot = w.level.to_local(hit)
	_foot.y = 0.0
	_mark.position = _foot + Vector3.UP * 0.03
	_mark.scale = Vector3(radius, 1.0, radius)
	var lens := head.origin + fwd * 0.3
	var d := lens - hit
	var dist := d.length()
	_spot.spot_angle = rad_to_deg(atan(radius / maxf(dist, 1.0))) * 1.15
	# cône oblique : son axe va de la tache à la caméra, mais sa base reste horizontale, posée sur la tache au sol
	_beam.global_transform = Transform3D(Basis(Vector3.RIGHT * radius, d, Vector3.BACK * radius), hit + d / 2.0)


## Le point p (étage) est-il dans la tache au sol ?
func covers(p: Vector3) -> bool:
	return Vector2(p.x - _foot.x, p.z - _foot.z).length() < radius


func foot() -> Vector3:
	return _foot
