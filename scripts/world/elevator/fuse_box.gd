class_name FuseBox
extends Node3D
## Tableau électrique de la cabine : boîtier gris fermé, capot à charnière droite (FuseCover) tenu par quatre vis
## (FuseScrew) qui entrent dans des entretoises, trois porte-fusibles dedans (FuseHolder) : LUMIÈRE, PORTES, MOTEUR. Ce
## que tiennent les porte-fusibles et ce qui en découle : Fuses. Ouvrable en fin de phase 2 seulement (Fuses.open) ;
## dès la phase 3, capot cabossé resté ouvert, plus rien ne s'y touche. Un fusible retiré prend un emplacement de l'inventaire et passe en
## main (Player.Tool.FUSE, FuseHand). La cabine ne part pas avec un fusible sur soi (busy) ; au départ, le capot se
## referme seul (FuseCover). Le fusible grillé
## fume (phases 1 et 2) : par la fente du capot, ou à son porte-fusible capot ouvert. Origine = centre du dos,
## contre la paroi ; façade vers +z local. Tout ce qu'il construit naît au calque de la cabine (CabinLight : jamais
## changé après coup).

const SIZE := Vector3(0.4, 0.46, 0.11)
const PITCH := 0.12  # écart entre deux porte-fusibles (m)

var w: MineFloor
var live := false  # notre cabine (pas celle d'un autre joueur, SpectateLift)
var cover: FuseCover
var smoke := CPUParticles3D.new()
var holders := {}  # porte-fusible -> FuseHolder
var _hinge: Node3D
var _fallen: Array[Node3D] = []  # vis tombées au sol de la cabine


func setup(world: MineFloor, ours: bool) -> void:
	w = world
	live = ours
	var front := SIZE.z
	var grey := w.material(Color(0.5, 0.51, 0.48))
	part(self, SIZE * Vector3(1, 1, 0.15), Vector3(0, 0, SIZE.z * 0.075), grey)  # dos : la paroi ne se voit plus
	for s in [-1, 1]:  # flancs, haut et bas : un caisson ouvert devant
		part(self, Vector3(0.012, SIZE.y, front), Vector3(s * (SIZE.x / 2 - 0.006), 0, front / 2), grey)
		part(self, Vector3(SIZE.x, 0.012, front), Vector3(0, s * (SIZE.y / 2 - 0.006), front / 2), grey)
	part(self, Vector3(SIZE.x - 0.024, SIZE.y - 0.024, 0.004), Vector3(0, 0, SIZE.z * 0.15 + 0.002), w.material(Color(0.16, 0.17, 0.18)))
	_posts(grey)
	for k in Fuses.HOLDERS.size():
		var h := FuseHolder.new()
		h.position = Vector3((k - 1) * PITCH, -0.04, SIZE.z * 0.15 + 0.03)
		h.rotation.z = randf_range(-0.03, 0.03)
		add_child(h)
		h.build(self, Fuses.HOLDERS[k])
		holders[h.id] = h
	_smoke()
	set_process(live)
	rebuild()


## Capot, vis et fusibles d'après la partie (construction, partie chargée, nouvelle phase, réveil après une mort).
func rebuild() -> void:
	if _hinge:
		_hinge.free()
	for s in _fallen:
		if is_instance_valid(s):
			s.free()
	_fallen.clear()
	Fuses.tidy()
	_hinge = Node3D.new()
	_hinge.position = Vector3(SIZE.x / 2, 0, SIZE.z + 0.006)  # charnière à droite : il s'ouvre vers la droite
	add_child(_hinge)
	cover = FuseCover.new()
	_hinge.add_child(cover)
	cover.build(self, _hinge)
	for h in holders.values():
		h.refresh()


## On peut y toucher : notre cabine, fin de la phase 2, sous tension (pas pendant un boss, ni au 0 où les portes
## prennent tout). Les fusibles, seulement à l'arrêt (FuseHolder) ; le capot, même pendant un trajet.
func on() -> bool:
	return live and Fuses.open() and w.elevator.powered


## Fusible sur soi : la cabine reste là (le capot, lui, se referme seul au départ : FuseCover).
func busy() -> bool:
	return live and GameState.carried.any(GameState.is_fuse)


## Appui sur un porte-fusible : retirer son fusible (dans l'inventaire, en main), poser celui de la main, ou les
## échanger.
func tap(id: String) -> void:
	var p := w.player
	var f: String = GameState.fuses.get(id, "")
	var held := p.slot.trim_prefix("fuse_") if p.tool == Player.Tool.FUSE and GameState.is_fuse(p.slot) else ""
	if held.is_empty() and f.is_empty():
		w.sfx.ui("error", -6.0)
		return
	GameState.fuses[id] = held
	if not held.is_empty():
		GameState.carry("fuse_" + held, false)
	if f.is_empty():
		p.tool = Player.Tool.NONE  # posé : mains vides
	else:
		GameState.carry("fuse_" + f, true)
		p.slot = "fuse_" + f
		p.tool = Player.Tool.FUSE
	p.show_tools(true)
	holders[id].refresh()
	w.sfx.at("click", holders[id].global_position, -4.0, 0.1)
	GameState.save_game()


## Portes refermées à la main au 0 (DoorPull) : leur fusible cède pour de bon, claquement et étincelles par la fente
## du capot.
func blow() -> void:
	Fuses.blow()
	holders.doors.refresh()
	var at := to_global(Vector3(0, SIZE.y / 2, SIZE.z))
	w.sfx.at("synth_fuse_pop", at, 0.0, 0.1)
	w.dust(at, Color(1.0, 0.85, 0.4))


## Vis sortie : elle tombe au sol de la cabine, en culbutant, et y reste jusqu'au prochain capot.
func dropped(screw: Node3D) -> void:
	var cabin := get_parent() as Node3D
	var at := cabin.to_local(screw.global_position)
	screw.get_parent().remove_child(screw)
	cabin.add_child(screw)
	screw.position = at
	_fallen.append(screw)
	var t := screw.create_tween().set_parallel()
	t.tween_property(screw, "position:y", 0.008, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.tween_property(screw, "position:z", at.z + randf_range(0.05, 0.2), 0.45)
	t.tween_property(screw, "rotation", Vector3(PI / 2, randf() * TAU, 0), 0.45)
	t.chain().tween_callback(func(): w.sfx.at("clink", screw.global_position, -10.0, 0.2))


## Entretoises aux quatre coins, du dos au capot : les vis du capot (FuseScrew) y entrent ; un trou sombre au bout.
func _posts(mat: Material) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.009
	tube.bottom_radius = 0.009
	tube.height = SIZE.z * 0.85 - 0.004
	tube.radial_segments = 8  # peu de facettes : DA carrée
	tube.rings = 1
	var hole := CylinderMesh.new()
	hole.top_radius = 0.004
	hole.bottom_radius = 0.004
	hole.height = 0.002
	hole.radial_segments = 6
	hole.rings = 1
	var dark := w.material(Color(0.03, 0.03, 0.03))
	for at in FuseCover.corners():
		for m in [[tube, mat, SIZE.z * 0.15 + tube.height / 2], [hole, dark, SIZE.z - 0.004]]:
			var mi := MeshInstance3D.new()
			mi.mesh = m[0]
			mi.material_override = m[1]
			mi.position = Vector3(at.x, at.y, m[2])
			mi.rotation.x = PI / 2
			mi.layers = MineFloor.CABIN
			add_child(mi)


func _process(_delta: float) -> void:
	var hot := ""  # porte-fusible du fusible grillé : il fume
	if not Fuses.fixed():
		for id in holders:
			if Fuses.live(id) == "burnt":
				hot = id
	smoke.emitting = not hot.is_empty()
	if hot.is_empty():
		return
	var top := Vector3(0, SIZE.y / 2 - 0.01, SIZE.z + 0.01)
	smoke.position = top if not cover.is_open() else holders[hot].position + Vector3(0, 0.06, 0.02)


## Fumée en cubes de pixels : elle monte en s'étalant et s'efface. Dans le repère de la cabine (elle la suit pendant
## un trajet), éclairée par son plafonnier.
func _smoke() -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mesh := w.cube(0.035).duplicate() as BoxMesh
	mesh.material = m
	smoke.mesh = mesh
	smoke.layers = MineFloor.CABIN
	smoke.amount = 14
	smoke.lifetime = 2.4
	smoke.emitting = false
	smoke.position = Vector3(0, SIZE.y / 2 - 0.01, SIZE.z + 0.01)
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	smoke.emission_box_extents = Vector3(SIZE.x / 2 - 0.03, 0.005, 0.008)
	smoke.direction = Vector3(0, 1, 0.5)
	smoke.spread = 25.0
	smoke.gravity = Vector3(0, 0.05, 0)
	smoke.initial_velocity_min = 0.06
	smoke.initial_velocity_max = 0.16
	smoke.damping_min = 0.02
	smoke.damping_max = 0.05
	smoke.angle_min = -30.0
	smoke.angle_max = 30.0
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.1
	var curve := Curve.new()  # elle s'étale
	curve.add_point(Vector2(0.0, 0.5))
	curve.add_point(Vector2(1.0, 1.8))
	smoke.scale_amount_curve = curve
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(0.2, 0.2, 0.21, 0.0), Color(0.3, 0.3, 0.31, 0.75), Color(0.5, 0.5, 0.52, 0.0)])
	smoke.color_ramp = g
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)


## Pavé du tableau, au calque de la cabine dès sa naissance.
static func part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position = pos
	mi.layers = MineFloor.CABIN
	parent.add_child(mi)
	return mi



