class_name WaterTap
extends StaticBody3D
## Évier : un tuyau qui sort du sol et finit en bec au-dessus d'une vasque sur pied. E sur le robinet (son propre
## corps, SinkTap) remplit la vasque (on voit l'eau monter) ; puis de 5 à 10 pressions de E sur la vasque (en rafale si
## on veut) boivent chacune une gorgée : le niveau baisse d'autant et l'hydratation remonte d'autant. La vasque reste pleine tant qu'on ne l'a pas vidée. L'eau est celle de l'inondation
## (WaterShader, au palier des graphismes), un rond à chaque gorgée. Origine = au sol contre le mur, face vers +z local.

const TOP := 1.3  # hauteur du bec
const BASIN_Y := 0.88  # fond de la vasque
const BASIN := Vector3(0.46, 0.17, 0.46)  # taille extérieure (carrée : l'écume du shader longe ses quatre bords)
const BASIN_Z := 0.3
const FILL_TIME := 1.8  # remplissage (s)
const SIP_GAP := 0.18  # écart mini entre deux gorgées (s)

var world: MineFloor
var sips := 0  # gorgées qu'il reste dans la vasque
var _total := 1  # gorgées d'une vasque pleine (tirage à chaque remplissage)
var _filling := false
var _last := -1.0
var level := 0.0  # niveau de l'eau, 0 (vide) à 1 (pleine)
var _water := MeshInstance3D.new()  # surface de l'eau, montée selon level
var _water_mat: ShaderMaterial
var _tier := -1
var _now := 0.0
var _ripples := PackedVector4Array()
var _next := 0
var _stream: MeshInstance3D
var _level_tween: Tween
var _rng := RandomNumberGenerator.new()


func setup(w: MineFloor) -> void:
	world = w
	_rng.randomize()
	var metal := w.material(Color(0.42, 0.44, 0.47))
	var steel := w.surface("steel", Color(0.6, 0.62, 0.65))
	_part(Vector3(0.07, TOP, 0.07), Vector3(0, TOP / 2, 0.07), metal)
	_part(Vector3(0.07, 0.07, 0.22), Vector3(0, TOP, 0.15), metal)
	_part(Vector3(0.05, 0.1, 0.05), Vector3(0, TOP - 0.06, 0.24), metal)
	_part(Vector3(0.12, 0.03, 0.03), Vector3(0, TOP + 0.06, 0.12), w.material(Color(0.7, 0.12, 0.1)))
	_part(Vector3(0.2, 0.06, 0.2), Vector3(0, 0.03, 0.07), w.material(Color(0.2, 0.2, 0.21)))  # bride au sol
	# Vasque : fond, quatre bords, pied qui descend au sol.
	var t := 0.03
	_part(Vector3(BASIN.x, t, BASIN.z), Vector3(0, BASIN_Y - t / 2, BASIN_Z), steel)
	for s in [-1, 1]:
		_part(Vector3(t, BASIN.y, BASIN.z), Vector3(s * (BASIN.x / 2 - t / 2), BASIN_Y + BASIN.y / 2, BASIN_Z), steel)
	_part(Vector3(BASIN.x, BASIN.y, t), Vector3(0, BASIN_Y + BASIN.y / 2, BASIN_Z + BASIN.z / 2 - t / 2), steel)
	_part(Vector3(BASIN.x, BASIN.y, t), Vector3(0, BASIN_Y + BASIN.y / 2, BASIN_Z - BASIN.z / 2 + t / 2), steel)
	_part(Vector3(0.14, BASIN_Y - t, 0.14), Vector3(0, (BASIN_Y - t) / 2, BASIN_Z - 0.05), metal)
	# Eau : un plan à la surface, habillé comme l'inondation.
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (BASIN.x - t * 2)
	_water.mesh = plane
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.visible = false
	add_child(_water)
	_ripples.resize(FloodWater.RIPPLES)
	_retier()
	var wm := StandardMaterial3D.new()  # le filet, trop fin pour le shader : sa couleur d'eau claire
	wm.albedo_color = Color(0.18, 0.46, 0.5, 0.75)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.05
	# Filet d'eau du bec à la vasque, le temps du remplissage.
	_stream = MeshInstance3D.new()
	_stream.mesh = Shapes.box(Vector3(0.03, TOP - 0.1 - BASIN_Y, 0.03))
	_stream.material_override = wm
	_stream.position = Vector3(0, (TOP - 0.1 + BASIN_Y) / 2, 0.24)
	_stream.visible = false
	add_child(_stream)
	var tap := SinkTap.new()
	tap.sink = self
	add_child(tap)
	_collider(tap, Vector3(0.2, TOP + 0.1, 0.3), Vector3(0, (TOP + 0.1) / 2, 0.15))
	_collider(self, BASIN, Vector3(0, BASIN_Y + BASIN.y / 2, BASIN_Z))


func _collider(body: Node3D, size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	body.add_child(col)


func _part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _set_level(k: float, time: float) -> void:
	if _level_tween:
		_level_tween.kill()
	_level_tween = create_tween()
	_level_tween.tween_property(self, "level", k, time).set_trans(Tween.TRANS_SINE)


## Palier des graphismes : le matériau de l'inondation au même palier (vérifié à chaque remplissage).
func _retier() -> void:
	var t: int = ArtStyle.QUALITY[maxi(world.look.level() - 1, 0)].get("water", 0)
	if t == _tier:
		return
	_tier = t
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WaterShader.shader(t)
	_water_mat.set_shader_parameter("half_size", BASIN.x / 2 - 0.03)
	_water.material_override = _water_mat


## Un rond à la surface, en p (monde).
func _ripple(p: Vector3, force: float) -> void:
	_ripples[_next] = Vector4(p.x, p.z, _now, force)
	_next = (_next + 1) % _ripples.size()


func _process(delta: float) -> void:
	_water.visible = level > 0.01
	if not _water.visible:
		return
	_now += delta
	_water.position = Vector3(0, BASIN_Y + 0.004 + level * (BASIN.y - 0.03), BASIN_Z)
	if _stream.visible and int(_now * 6.0) != int((_now - delta) * 6.0):  # le filet trouble la surface
		_ripple(to_global(Vector3(0, 0, 0.24)), 0.12)
	_water_mat.set_shader_parameter("now", _now)
	_water_mat.set_shader_parameter("ripples", _ripples)


## E sur la vasque pleine : une gorgée par pression ; la dernière la vide (tâche de besoin finie).
func interact() -> void:
	if not usable():
		return
	GameState.journal.record("prop", "tap")
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last < SIP_GAP:
		return
	_last = now
	sips -= 1
	_set_level(float(sips) / _total, 0.25)
	_ripple(to_global(Vector3(randf_range(-0.08, 0.08), 0, BASIN_Z + randf_range(-0.08, 0.08))), 0.3)
	world.sfx.at("synth_gulp", global_position + Vector3(0, 1.2, 0.35), -3.0, 0.12, 0.0)
	if Needs.unlocked("drink"):
		world.needs.relieve("drink", float(Economy.data.needs.drink.relief) / _total)
	if sips <= 0:
		world.sfx.at("water", global_position + Vector3(0, 0.9, 0.27), -10.0)
		world.needs.done.emit("drink")


## E sur le robinet (SinkTap) : vasque vide, la remplit.
func fill() -> void:
	if not tap_usable():
		return
	GameState.journal.record("prop", "tap")
	_filling = true
	_total = _rng.randi_range(5, 10)
	_retier()
	var c := to_global(Vector3(0, 0, BASIN_Z))  # l'évier a pu bouger (anomalies) : écume le long de ses bords
	_water_mat.set_shader_parameter("center", Vector2(c.x, c.z))
	_stream.visible = true
	world.sfx.at("water", global_position + Vector3(0, 1.0, 0.24), -4.0)
	_set_level(1.0, FILL_TIME)
	create_tween().tween_interval(FILL_TIME).finished.connect(func():
		_stream.visible = false
		sips = _total
		_filling = false)


func _free() -> bool:
	return world.needs.locked() == "" and not world.needs.busy() and not _filling


func usable() -> bool:
	return _free() and sips > 0


func hint() -> String:
	var why: String = world.needs.locked()
	if why != "":
		return why
	return tr("DRINK") if sips > 0 else ""


func tap_usable() -> bool:
	return _free() and sips <= 0


func tap_hint() -> String:
	var why: String = world.needs.locked()
	if why != "":
		return why
	return tr("FILL_SINK") if sips <= 0 else ""
