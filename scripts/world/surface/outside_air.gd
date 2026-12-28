class_name OutsideAir
extends Node
## L'air du dehors au 0, portes grandes ouvertes (SurfaceArrival) : vent mort ; dans la cabine, les bouches
## d'aspiration le chassent et rien n'arrive. Dès le premier pas passé la porte, un décompte caché part (balance.json :
## surface.outside_death, tiré au hasard), sans retour, même rentré dans la cabine. Tout monte jusqu'au bout : noir et
## blanc (comme la soif), flou, paupières qui faiblissent de plus en plus souvent, cœur qui s'emballe, souffle court.
## Au bout : DeathFall. Il tient le post-traitement à la place des besoins (NeedsEffects.override) jusqu'au réveil.
## Sons du dehors (vent, tonnerre de SurfaceStorm : heard) : montent quand les portes s'ouvrent, coupés quand on les
## referme (shut : le décompte, lui, continue), fondus à la mort.

const OUT_Z := 0.3  # passé le seuil de la porte (m, repère du 0)
const WEAK_FROM := 0.25  # part du décompte d'où les paupières faiblissent
const RISE := 1.5  # sons du dehors : portes qui s'ouvrent (s)
const HUSH := 0.3  # portes refermées (s)
const FADE := 3.0  # à la mort (s)
const WIND := -17.0  # dB

var w: MineFloor
var _t := -1.0  # depuis la sortie (s) ; -1 : pas encore sorti
var _end := 0.0
var _beat := 0.0
var _breath := 0.0
var _weak := 0.0
var _wind: AudioStreamPlayer3D
var _post: ShaderMaterial
var _done := false
var _shut := false
var _ear := 0.0  # sons du dehors, de 0 à 1


func _init(world: MineFloor) -> void:
	w = world
	name = "OutsideAir"


## Sons du dehors au 0 (surface : le 0), de 0 (portes fermées, mort) à 1.
static func heard(surface: Node) -> float:
	var air := surface.get_node_or_null("OutsideAir") as OutsideAir if is_instance_valid(surface) else null
	return air._ear if air else 0.0


## Portes refermées à la main après être sorti : plus un bruit du dehors, mais il est perdu (le décompte continue).
func shut() -> void:
	_shut = true


## Sorti : le décompte court (on ne peut plus rien pour lui).
func out() -> bool:
	return _t >= 0.0


func _ready() -> void:
	_wind = w.sfx.loop("synth_dead_wind", w.player.global_position + Vector3.UP * 2.0, -80.0)


func _process(delta: float) -> void:
	var quiet := _done or _shut
	_ear = move_toward(_ear, 0.0 if quiet else 1.0, delta / (FADE if _done else (HUSH if _shut else RISE)))
	if is_instance_valid(_wind):
		_wind.global_position = w.player.global_position + Vector3.UP * 2.0
		_wind.volume_db = WIND + linear_to_db(maxf(_ear, 0.0001))
	if _done:
		return
	if _t < 0.0:
		if (get_parent() as Node3D).to_local(w.player.global_position).z < OUT_Z:
			return
		_t = 0.0
		var r: Array = Economy.data.surface.outside_death
		_end = randf_range(float(r[0]), float(r[1]))
		w.needs.effects.override = true
		if is_instance_valid(w.post):
			_post = (w.post.get_child(0) as ColorRect).material as ShaderMaterial
	_t += delta
	var k := clampf(_t / _end, 0.0, 1.0)
	if _post:
		_post.set_shader_parameter("desat", smoothstep(0.0, 0.8, k))
		_post.set_shader_parameter("blur", k * (0.25 + 0.6 * k) * (0.7 + 0.3 * sin(_t * 1.7)))
		_post.set_shader_parameter("edge_blur", smoothstep(0.3, 1.0, k))
	_beat -= delta
	if _beat <= 0.0:
		_beat = lerpf(0.95, 0.4, k)
		w.sfx.ui("synth_heart", lerpf(-14.0, -1.0, k))
	_breath -= delta
	if _breath <= 0.0:
		_breath = lerpf(2.6, 1.2, k) * randf_range(0.85, 1.15)
		w.sfx.ui("synth_breath", lerpf(-22.0, -8.0, k))
	_weak -= delta
	if k > WEAK_FROM and _weak <= 0.0:
		_weak = lerpf(3.0, 1.1, k)
		w.needs.effects.lids.weaken(0.1 + 0.3 * k)
	if k >= 1.0:
		_done = true
		DeathFall.begin(w)


func _exit_tree() -> void:
	if not is_instance_valid(w):
		return
	w.sfx.stop_loop(_wind)
	if not w.has_node("DeathFall"):
		w.needs.effects.override = false
