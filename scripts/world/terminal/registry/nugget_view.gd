class_name NuggetView
extends TextureRect
## Pépite du Registre (TerminalOres) : un cube au matériau du jeu (aplat toon, rouge lumineux des boss, or animé), qui
## tourne sur lui-même en flottant, dans un petit monde à part (SubViewport à fond transparent), cerné comme le reste.
## Rendu seulement le temps que sa fiche est à l'écran : il meurt avec elle.

const PX := Vector2i(220, 220)  # plus fin que sa place à l'écran : l'écran cathodique le réduit

var _vp := SubViewport.new()
var _pivot := Node3D.new()
var _t := 0.0
var spin := 0.9  # vitesse de rotation (rad/s) ; la Bourse la ralentit beaucoup (MarketScreens)


static func make(w: MineFloor, id: String) -> NuggetView:
	var v := NuggetView.new()
	var vp := v._vp
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = PX
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	v.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.75)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_energy = 1.2
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.transform = Transform3D(Basis(), Vector3(0, 0.1, 0.75)).looking_at(Vector3.ZERO, Vector3.UP)
	vp.add_child(cam)
	vp.add_child(v._pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = w.cube(Fragment.SIZE)
	mi.material_override = material(w, id)
	mi.rotation = Vector3(0.45, 0.6, 0.2)  # de trois quarts : trois faces à la fois
	v._pivot.add_child(mi)
	CelShading.outlines(w, vp)
	v.texture = vp.get_texture()
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


## Matériau de la pépite : celui du jeu.
static func material(w: MineFloor, id: String) -> Material:
	match id:
		"red":
			return w.material(BossNubs.RED, true)
		"golden":
			var sh := Shader.new()
			sh.code = ArtShaders.GOLD_NUB
			var m := ShaderMaterial.new()
			m.shader = sh
			return m
	return w.material(Economy.color(id))


func _process(delta: float) -> void:
	_t += delta
	_pivot.rotation.y = _t * spin
	_pivot.position.y = sin(_t * 1.6) * 0.025  # elle flotte
