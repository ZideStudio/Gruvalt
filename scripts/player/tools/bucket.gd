class_name Bucket
extends Node3D
## Seau blanc en main (outil 2, entre la pioche et l'aspirateur), avec sa propre réserve (GameState.bucket), bornée
## par sa capacité. Action principale ou E, maintenus : il ramasse la pépite visée et ses voisines, à la portée des
## gants ; action secondaire (ou E sans pépite visée) : il se renverse vers l'avant et les pépites en tombent une à
## une, plus lentement que l'aspirateur n'expulse (balance.json, "bucket_pour") : on le vide au-dessus du collecteur
## ou du stockage. Penché vers l'avant, on ne voit presque pas dedans : les pépites qui dépassent du bord, à leurs
## couleurs, disent qu'il est presque plein ; trois petites LED sur la poignée de l'anse aussi, comme la jauge de
## l'aspirateur.

const SIZE := 1.7  # grossi comme s'il était tout près (les pépites dedans avec)
const REST := Vector3(0.45, -0.4, -0.6)
const LOOK := Vector3(-0.2, 0, -0.08)  # penché vers l'avant : le bord cache presque tout l'intérieur
const POUR_AT := Vector3(0.42, -0.38, -0.72)  # renversé : un peu plus loin, toujours à droite
const POUR := Vector3(-1.9, 0, 0)  # ouverture vers l'avant, un peu vers le bas
const TIP := 0.3  # temps pour le renverser ou le redresser (s)
const H := 0.17
const TOP := 0.085  # rayon au bord
const BOTTOM := 0.066  # rayon au fond
## Tas qui affleure puis dépasse du bord, couche par couche : [pépites, hauteur par rapport au bord, rayon]. Étalé
## jusqu'à la paroi et presque plat : un dôme bas, pas une pyramide.
const PILE := [[9, -0.012, 0.055], [5, -0.007, 0.03], [1, -0.003, 0.0], [8, 0.006, 0.046], [4, 0.013, 0.02]]
const FROM := 0.6  # remplissage où la première couche affleure ; plein, tout le tas dépasse
const RADIUS := 0.6  # voisines ramassées avec la pépite visée (comme les gants)
const SPEED := 2.5  # élan des pépites qui en tombent, vers où l'on regarde (m/s)

var p: Player
var _nugs: Array[MeshInstance3D] = []
var _leds: Array[MeshInstance3D] = []  # jauge, sur la poignée
var _tween: Tween
var _pouring := false
var _next := 0.0  # avant la prochaine pépite versée (s)
var _hold := 0.0  # action maintenue depuis le dernier coup de seau (s)
var _held_at := 0  # dernière frame physique où elle l'était


func build(player: Player) -> void:
	p = player
	shape(p.world)
	visibility_changed.connect(_on_visibility)
	GameState.items_changed.connect(_fill)
	GameState.money_changed.connect(_fill)  # un achat peut agrandir le seau
	_fill()


## Le seau seul, sans joueur ni réserve (vue d'un autre joueur : SpectateHand), au skin porté (tag).
func shape(w: MineFloor, skin := "") -> void:
	position = REST
	rotation = LOOK
	scale = Vector3.ONE * SIZE
	var white := w.material(Color(0.93, 0.93, 0.9))
	var steel := w.material(Color(0.6, 0.62, 0.65))
	_cone(TOP, BOTTOM, H, 0.0, white, false)  # paroi, ouverte en haut
	var inner := w.material(Color(0.78, 0.78, 0.76))
	_cone(TOP - 0.006, BOTTOM - 0.006, H - 0.006, 0.003, inner, true)  # dedans, à l'ombre
	_ring(TOP - 0.001, 0.012, H / 2, white)  # bord roulé, par-dessus les deux parois
	_ring(lerpf(BOTTOM, TOP, 0.25) + 0.004, 0.004, -H / 4, white)  # nervure
	# Anse : un fil d'acier d'une oreille à l'autre, retombée vers l'arrière : elle ne cache pas le tas.
	var bail := Node3D.new()
	bail.position.y = H / 2 - 0.014
	bail.rotation.x = -0.55
	add_child(bail)
	var r := TOP + 0.008
	var wire := CylinderMesh.new()
	wire.top_radius = 0.003
	wire.bottom_radius = 0.003
	wire.height = 2.0 * r * sin(PI / 18.0) + 0.002
	wire.radial_segments = 6
	for k in 9:
		var a := PI * (k + 0.5) / 9.0
		var seg := MeshInstance3D.new()
		seg.mesh = wire
		seg.position = Vector3(cos(a), sin(a), 0) * r
		seg.rotation.z = a  # l'axe du tronçon suit l'arc
		seg.material_override = steel
		bail.add_child(seg)
	var grip_mat := w.material(Color(0.16, 0.17, 0.19))
	var grip := _part(_tube(0.008, 0.045), Vector3(0, r, 0), grip_mat, bail)
	grip.rotation.z = PI / 2
	for k in 3:  # côté tourné vers le joueur, le seau penché
		_leds.append(_part(Shapes.rounded_box(Vector3(0.006, 0.004, 0.003)), Vector3((k - 1) * 0.011, r, 0.0085), null, bail))
	for s in [-1, 1]:  # oreilles
		_part(Shapes.rounded_box(Vector3(0.008, 0.022, 0.018)), Vector3(s * (TOP - 0.001), H / 2 - 0.014, 0), steel, self)
	for layer in PILE.size():
		var n: int = PILE[layer][0]
		for k in n:
			var a := k * TAU / n + layer * 0.8 + randf_range(-0.25, 0.25)
			var rad: float = PILE[layer][2] * randf_range(0.9, 1.05)
			var at := Vector3(cos(a), 0, sin(a)) * rad + Vector3(0, H / 2 + PILE[layer][1], 0)
			var nug := _part(w.cube(0.028), at + Vector3(randf_range(-0.004, 0.004), randf_range(-0.003, 0.003), 0), null, self)
			nug.rotation = Vector3(randf(), randf(), randf()) * TAU
			_nugs.append(nug)
	SkinPalettes.tag(w, self, "bucket", {white: "body", steel: "steel", inner: "inner", grip_mat: "grip"}, skin)
	set_process(false)
	for nug in _nugs:
		nug.visible = false
	VacuumGun.light(_leds, 0.0, w)


func _part(mesh: Mesh, pos: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _tube(radius: float, length: float) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 10
	return cm


## Tronc de cône debout, ouvert en haut ; inside : faces retournées, pour l'intérieur (le fond s'y voit d'en haut).
func _cone(top: float, bottom: float, h: float, y: float, mat: Material, inside: bool) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = 20
	cm.rings = 1
	cm.cap_top = false
	cm.flip_faces = inside
	_part(cm, Vector3(0, y, 0), mat, self)


func _ring(radius: float, thick: float, y: float, mat: Material) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = radius - thick / 2
	tm.outer_radius = radius + thick / 2
	tm.rings = 24
	tm.ring_segments = 6
	_part(tm, Vector3(0, y, 0), mat, self)


func full() -> bool:
	return GameState.bucket_count() >= GameState.bucket_capacity()


## Action secondaire ou E maintenus (Player) : un coup de seau toutes les bucket_scoop secondes, sur ce qui est visé.
func hold(delta: float) -> void:
	var frame := Engine.get_physics_frames()
	_hold = _hold + delta if frame - _held_at <= 1 else 0.0  # le premier coup part à l'appui (scoop)
	_held_at = frame
	if _hold >= float(Economy.data.bucket_scoop):
		_hold = 0.0
		scoop(p.target)


## Ramasse la pépite visée et ses voisines, autant qu'il reste de place ; press : à l'appui, un seau plein le dit.
func scoop(c: Object, press := false) -> void:
	var first: Fragment = c as Fragment if is_instance_valid(c) else null
	if first == null or _pouring:
		return
	var room := GameState.bucket_capacity() - GameState.bucket_count()
	if room <= 0:
		if press:
			p.world.sfx.at("full", global_position, -6.0)
		return
	var pos := first.global_position
	var got := p.world.fragments_near(pos, RADIUS).slice(0, room)
	for f in got:
		GameState.scoop(f.mat, f.value)
		f.deactivate()
	GameState.journal.record("scoop", "", got.size())
	p.world.sfx.at("pick", pos, -6.0, 0.12)
	if full():  # rempli par ce coup-ci, comme le « zap » de l'aspirateur
		p.world.sfx.at("full", global_position, -6.0)
	_move(REST + Vector3(0, -0.04, -0.05), LOOK - Vector3(0.5, 0, 0), 0.06)  # coup de seau, puis retour
	_tween.chain().tween_property(self, "position", REST, 0.14)
	_tween.tween_property(self, "rotation", LOOK, 0.14)


## Action principale (ou E sans pépite visée) : le seau se renverse, puis les pépites en tombent une à une.
func pour() -> void:
	if _pouring or GameState.bucket_count() == 0:
		return
	_pouring = true
	_next = TIP  # la première tombe une fois le seau renversé
	set_process(true)
	_move(POUR_AT, POUR, TIP)


func _move(pos: Vector3, rot: Vector3, time: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, "position", pos, time)
	_tween.tween_property(self, "rotation", rot, time)


func _process(delta: float) -> void:
	_next -= delta
	while _pouring and _next <= 0.0:
		_next += 1.0 / float(Economy.data.bucket_pour)
		_spill()


## Une pépite tirée au hasard tombe de l'ouverture, vers le réticule (tout droit s'il vise trop près) ; vide, le
## seau se redresse.
func _spill() -> void:
	var m := Stash.pick(GameState.bucket)
	if not m.is_empty():
		var out := to_global(Vector3(0, H / 2 + 0.03, 0))
		var from := p.cam.global_position
		var fwd := -p.cam.global_basis.z
		var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + fwd * 3.0, 1))
		var dir: Vector3 = (hit.position - out).normalized() if hit and from.distance_to(hit.position) > 1.2 else fwd
		var spread := Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * 0.3
		p.world.spawn_fragment(m, GameState.spill(m), out, dir * SPEED + spread + p.velocity * 0.5)
		p.world.sfx.at("clink", out, -10.0, 0.2)
		rotation.z = randf_range(-0.05, 0.05)  # le seau tressaute à chaque pépite
	if GameState.bucket_count() == 0:
		_pouring = false
		set_process(false)
		_move(REST, LOOK, TIP)


## Rangé : il se redresse d'un coup, ce qui reste dedans y reste. Pris en main : les pépites tenues à la main y
## tombent (au sol s'il est plein).
func _on_visibility() -> void:
	if not visible:
		if _tween:
			_tween.kill()
		_pouring = false
		set_process(false)
		position = REST
		rotation = LOOK
		return
	for f in p.held:
		if f.active and GameState.scoop(f.mat, f.value):
			f.deactivate()
	p.held.clear()


## Tas : rien sous FROM du seau rempli, puis couche après couche jusqu'au plein, aux couleurs de ce qu'il contient.
func _fill() -> void:
	var colors: Array[Color] = []
	for m in Stash.order(GameState.bucket):
		for k in int(GameState.bucket[m].n):
			colors.append(Economy.color(m))
	var fill := float(colors.size()) / maxi(GameState.bucket_capacity(), 1)
	VacuumGun.light(_leds, fill, p.world)
	var shown := ceili(_nugs.size() * clampf((fill - FROM) / (1.0 - FROM), 0.0, 1.0))
	for i in _nugs.size():
		_nugs[i].visible = i < shown
		if i < shown:
			_nugs[i].material_override = p.world.material(colors[floori(float(i) / shown * colors.size())])
