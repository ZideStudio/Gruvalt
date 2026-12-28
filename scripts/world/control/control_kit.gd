class_name ControlKit
extends Node
## Ce que toutes les salles de monitoring (ControlRoom) partagent, gardé sous MineFloor : matériaux, lots de décor
## (ControlBatch, un par taille de trappe), et l'image du grand écran de suivi (ControlScreen), rendue une fois pour
## toutes les salles, seulement quand l'une d'elles est en vue.

const HOLO := Color(0.25, 0.85, 1.0)
const ALERT := Color(1.0, 0.14, 0.08)  # étage de boss
const REFRESH := 0.25  # l'étage en cours se lit en direct pendant les trajets (s)

var w: MineFloor
var monitor := ControlShaders.make(ControlShaders.MONITOR)
var monitor_red := ControlShaders.make(ControlShaders.MONITOR)
var ghost := ControlShaders.holo(HOLO, 0.45, 4.0)  # blocs à venir sur la trappe
var print_holo := ControlShaders.holo(HOLO, 0.8)
var beam := ControlShaders.beam(HOLO)
var rock: Material
var nub_mat := StandardMaterial3D.new()
var panel_mat: ShaderMaterial  # grand écran
var _batches := {}
var _screen: ControlScreen
var _vp := SubViewport.new()
var _seen := -1000  # dernière image où une salle était en vue
var _wait := 0.0


static func of(world: MineFloor) -> ControlKit:
	var k := world.get_node_or_null("ControlKit") as ControlKit
	if k == null:
		k = ControlKit.new()
		k.name = "ControlKit"
		k.w = world
		k._make()
		world.add_child(k)
	return k


func _make() -> void:
	monitor_red.set_shader_parameter("alert", 1.0)
	rock = w.surface("rock", MineFloor.GREY, true, true)
	nub_mat.vertex_color_use_as_albedo = true
	nub_mat.vertex_color_is_srgb = true
	nub_mat.disable_ambient_light = true
	CelShading.toon(nub_mat)
	_vp.disable_3d = true
	_vp.size = ControlScreen.RES
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	_screen = ControlScreen.new()
	_screen.w = w
	_vp.add_child(_screen)
	var sh := Shader.new()
	sh.code = ScreenUI.SHADER
	panel_mat = ShaderMaterial.new()
	panel_mat.shader = sh
	panel_mat.set_shader_parameter("screen_tex", _vp.get_texture())
	panel_mat.set_shader_parameter("scan", 0.06)
	panel_mat.set_shader_parameter("gain", 1.15)


## Lot de décor key, rempli par fill(lot) à la première demande.
func batch(key: String, fill: Callable) -> ControlBatch:
	if not _batches.has(key):
		var b := ControlBatch.new()
		fill.call(b)
		_batches[key] = b.bake(monitor)
	return _batches[key]


## Une salle est en vue : le grand écran se tient à jour.
func seen() -> void:
	_seen = Engine.get_process_frames()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or Engine.get_process_frames() - _seen > 2:
		return
	_wait = REFRESH
	if _screen.refresh():
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
