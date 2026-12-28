class_name PlayerShadow
extends Node3D
## Ombre du joueur. Le corps n'a pas de maillage visible : un mannequin grossier en capsules, rendu seulement dans les
## ombres (projecteurs de la grille, graphismes épiques), tient une copie de l'outil en main à taille réelle et en
## reprend les gestes (coup de pioche, seau renversé, aspirateur qui vise). Les outils vus à l'écran, tout près de
## l'œil et grossis, ne portent plus d'ombre : la leur flottait sans corps. Partout, une tache sous les pieds (Decal),
## seule ombre en dessous des graphismes épiques.

const SHOULDER := Vector3(0.21, 1.42, 0.0)  # épaule droite, debout (la gauche en miroir)
const HIP := Vector3(0.1, 0.88, 0.0)  # hanche droite
const ARM := 0.6
const LEG := 0.94  # de la hanche à un peu sous le sol : le bout touche encore au plus fort du pas
## Marche, à pleine vitesse (Player.SPEED). Tout suit la vitesse lissée : chaque geste s'installe et s'éteint en douceur.
const SWING := 0.3  # balancement des jambes, le long du déplacement (rad)
const STRIDE := 2.4  # cycle de pas (m) : au-delà de TAU × SWING × LEG, un pied ne recule jamais par rapport au sol
const LIFT := 0.12  # la jambe qui avance se replie d'autant (part de sa longueur) : le pied quitte le sol
const LEAN := 0.08  # buste penché vers où l'on va (rad)
const ARM_SWING := 0.35  # bras libres, à l'opposé des jambes (rad)
const BOB := 0.05  # bras qui tiennent l'outil : léger hochement à chaque pas (rad)
const EASE := 7.0  # lissage de la vitesse (1/s) : départs, arrêts et virages progressifs
const AIR := 0.12  # plus longtemps sans sol (s), on ne marche plus ; un bord de bloc ou une marche ne compte pas

var p: Player
var _upper := Node3D.new()  # tronc, tête et bras, autour des hanches : descend accroupi, penche dans la course
var _legs: Array[Node3D] = []  # gauche, droite
var _arms: Array[Node3D] = []  # gauche, droite : pivots aux épaules, bras le long de -y
var _hand := Node3D.new()  # bout du bras droit
var _tools := {}  # Player.Tool -> [outil à l'écran, sa copie dans la main]
var _held := Player.Tool.NONE  # outil affiché à l'écran
var _vel := Vector2.ZERO  # vitesse lissée, dans le repère du joueur (x : droite, y : arrière)
var _air := 0.0  # temps passé sans sol (s)
var _step := 0.0  # phase du pas
var _decal: Decal  # tache sombre sous les pieds, portée par le joueur


func setup(player: Player) -> void:
	p = player
	_blob()
	add_child(_upper)
	_upper.position.y = HIP.y
	_part(_upper, _capsule(0.17, 0.72), Vector3(0, 1.2 - HIP.y, 0), Vector3.ZERO, Vector3(1.3, 1, 0.75))  # tronc
	_part(_upper, _sphere(0.13), Vector3(0, 1.67 - HIP.y, 0))  # tête
	for side in [-1.0, 1.0]:
		# Jambe un peu enfoncée dans le sol, semelle large et plate juste au-dessus : au contact, le flou des
		# projecteurs (étiré au sol par leur lumière rasante) mêle pour moitié le sol éclairé ; cette matière tout
		# autour des pieds y garde une ombre franche.
		var leg := _limb(self, Vector3(HIP.x * side, HIP.y, 0), _capsule(0.09, LEG))
		_part(leg, _sphere(0.15), Vector3(0, 0.12 - HIP.y, -0.05), Vector3.ZERO, Vector3(0.75, 0.33, 1.2))
		_legs.append(leg)
		_arms.append(_limb(_upper, Vector3(SHOULDER.x * side, SHOULDER.y - HIP.y, 0), _capsule(0.055, ARM)))
	_hand.position.y = -ARM
	_arms[1].add_child(_hand)
	_tools[Player.Tool.PICKAXE] = [p.pick, _pickaxe()]
	_tools[Player.Tool.BUCKET] = [p.bucket, _bucket()]
	_tools[Player.Tool.VACUUM] = [p.vac, _vacuum()]
	for t in _tools.values():
		_no_shadow(t[0])
		t[0].visibility_changed.connect(_sync)
	_sync()
	p.add_child(self)
	p.world.look.detail(self, 3)
	set_process(visible)
	visibility_changed.connect(func(): set_process(visible))


## Mode cinématique : ombre et tache retirées du monde, comme si le joueur n'existait pas (hors de l'arbre : ni rendu
## ni process, sans toucher la visibilité qu'en garde le niveau de graphismes).
func vanish(on: bool) -> void:
	for n: Node in [self, _decal]:
		if on and n.get_parent():
			p.remove_child(n)
		elif not on and not n.get_parent():
			p.add_child(n)


## Copie de l'outil affiché à l'écran : aucune s'il est rangé ou caché (vue écran).
func _sync() -> void:
	_held = Player.Tool.NONE
	for t in _tools:
		_tools[t][1].visible = _tools[t][0].visible
		if _tools[t][0].visible:
			_held = t


## Image par image, sur la vitesse lissée : la pose suit le temps réel et non les pas de physique (un, deux ou aucun
## selon l'image), et chaque geste s'installe ou s'éteint progressivement. À l'arrêt, elle se fige : rien à redessiner.
func _process(delta: float) -> void:
	_air = 0.0 if p.is_on_floor() else _air + delta
	var target := Vector2.ZERO
	if _air < AIR and not p.motion.sliding:
		var local := p.velocity * p.global_basis  # dans le repère du joueur (base orthonormée)
		target = Vector2(local.x, local.z)
	_vel = _vel.lerp(target, 1.0 - exp(-EASE * delta))
	if target == Vector2.ZERO and _vel.length_squared() < 1e-4:
		_vel = Vector2.ZERO
	var speed := _vel.length()
	var pace := minf(speed / Player.SPEED, 1.0)
	var dir := _vel / speed if speed > 0.0 else Vector2.ZERO
	_step = fmod(_step + speed * delta / STRIDE * TAU, TAU)
	var drop := PlayerMovement.STAND_H - p.motion.cap.height
	var bend := maxf((HIP.y - drop) / HIP.y, 0.3)
	_upper.position.y = HIP.y - drop
	_upper.rotation = Vector3(dir.y, 0, -dir.x) * LEAN * pace
	_upper.scale.x = -1.0 if Settings.get_value("left_tools") else 1.0  # outils à gauche : bras en miroir, comme à l'écran
	# Jambes balancées le long du déplacement (de côté en pas chassés) ; celle qui avance se replie. Accroupi, les
	# hanches descendent avec le buste et les jambes raccourcissent : les pieds restent au sol.
	var s := sin(_step) * SWING * pace
	var lift := cos(_step) * LIFT * pace
	for i in 2:
		var d := s if i == 0 else -s
		_legs[i].position.y = HIP.y - drop
		_legs[i].rotation = Vector3(-d * dir.y, 0, d * dir.x)
		_legs[i].scale.y = bend * (1.0 - maxf(lift if i == 0 else -lift, 0.0))
	_pose(sin(_step) * ARM_SWING * pace * dir.y, sin(_step * 2.0) * BOB * pace)


## Bras droit levé de « right » vers l'avant, outil incliné de « tilt » ; le gauche balance à l'opposé de sa jambe, ou
## aide à tenir. arm : balancement du bras gauche libre ; bob : hochement des bras qui tiennent l'outil.
func _pose(arm: float, bob: float) -> void:
	var pitch := p.cam.rotation.x
	var right := -arm
	var left := arm
	var inward := 0.0
	var tilt := 0.0
	match _held:
		Player.Tool.PICKAXE:
			right = 0.8 + pitch * 0.4 - (Pickaxe.REST - p.pick.rotation.x) * 0.35 + bob  # le bras s'abaisse au coup
			tilt = p.pick.rotation.x + pitch * 0.5
			left = right * 0.9
			inward = 0.35
		Player.Tool.BUCKET:
			var pour := clampf((Bucket.LOOK.x - p.bucket.rotation.x) / (Bucket.LOOK.x - Bucket.POUR.x), 0.0, 1.0)
			right = lerpf(-arm * 0.5, 1.2, pour)  # pendu, il balance moins
			tilt = Bucket.POUR.x * pour
		Player.Tool.VACUUM:
			right = clampf(PI / 2 + pitch, 0.15, 2.9) + bob  # vise avec le regard
			tilt = pitch
			left = right * 0.8
			inward = 0.3
	_arms[1].rotation.x = right
	_arms[0].rotation = Vector3(left, 0, inward)
	_hand.rotation.x = tilt - right


func _pickaxe() -> Node3D:
	var n := _holder()
	_part(n, _capsule(0.03, 0.85), Vector3(0, 0.25, 0))  # manche, tenu par le bas
	_part(n, _capsule(0.045, 0.55), Vector3(0, 0.62, -0.06), Vector3(PI / 2, 0, 0))  # fer
	return n


func _bucket() -> Node3D:
	var n := _holder()
	var m := CylinderMesh.new()
	m.top_radius = 0.14
	m.bottom_radius = 0.11
	m.height = 0.3
	m.radial_segments = 10
	m.rings = 0
	_part(n, m, Vector3(0, -0.12, 0))
	return n


func _vacuum() -> Node3D:
	var n := _holder()
	_part(n, _capsule(0.075, 0.42), Vector3(0, 0.02, -0.1), Vector3(PI / 2, 0, 0))  # corps
	_part(n, _capsule(0.045, 0.3), Vector3(0, 0.02, -0.38), Vector3(PI / 2, 0, 0))  # buse
	_part(n, _sphere(0.08), Vector3(0, 0.12, -0.02))  # réservoir
	return n


func _holder() -> Node3D:
	var n := Node3D.new()
	n.visible = false
	_hand.add_child(n)
	return n


## Membre pendu à son pivot (épaule, hanche), le long de -y.
func _limb(parent: Node3D, at: Vector3, mesh: CapsuleMesh) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	parent.add_child(pivot)
	_part(pivot, mesh, Vector3(0, -mesh.height / 2, 0))
	return pivot


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, rot := Vector3.ZERO, size := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(mi)


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 8
	m.rings = 1
	return m


static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = 8
	m.rings = 4
	return m


static func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)


## Tache sous les pieds, projetée vers le bas : un seul Decal, qui s'efface avec la hauteur et sur les faces verticales.
func _blob() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 1))
	g.set_color(1, Color(0, 0, 0, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var d := Decal.new()
	d.texture_albedo = tex
	d.modulate = Color(1, 1, 1, 0.5)
	d.size = Vector3(0.7, 3.0, 0.7)
	d.position.y = -1.3  # de 2,8 m sous les pieds à 0,2 m au-dessus : suit le sol pendant un saut
	d.lower_fade = 0.6
	d.upper_fade = 0.05
	d.normal_fade = 0.6
	_decal = d
	p.add_child(d)
