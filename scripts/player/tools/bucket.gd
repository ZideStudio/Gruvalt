class_name Bucket
extends Node3D
## Seau blanc en main (outil 2, entre la pioche et l'aspirateur), avec sa propre réserve (GameState.bucket), bornée
## par sa capacité (« compactage », bucket_size). Action secondaire ou E, maintenus : un coup d'écope toutes les
## bucket_scoop s prend les bucket_grab pépites les plus proches du point visé (le sol, un bloc, une pépite, à portée
## des mains), dans bucket_reach autour ; elles filent dans le seau (BucketAnim). Action principale (ou E sans rien à
## prendre) maintenue : il se renverse vers l'avant, secoué, et les pépites en tombent une à une (« coup de poignet »,
## bucket_pour par seconde en secouant la vue de gauche à droite, sinon la moitié du dernier niveau en moins : rate) ;
## lâchée, il se redresse. On le vide au-dessus du collecteur ou du stockage. Penché vers l'avant, on ne voit presque
## pas dedans : les pépites qui dépassent du bord, à leurs couleurs, disent qu'il est presque plein ; trois petites
## LED sur la poignée de l'anse aussi, comme la jauge de l'aspirateur.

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
const SPEED := 2.5  # élan des pépites qui en tombent, vers où l'on regarde (m/s)

var p: Player
var nugs: Array[MeshInstance3D] = []  # tas qui affleure (BucketModel)
var leds: Array[MeshInstance3D] = []  # jauge, sur la poignée
var anim: BucketAnim  # coup d'écope, pépites qui filent dedans, secousse du versement (seau du joueur seulement)
var pouring := false
var _tween: Tween
var _next := 0.0  # avant la prochaine pépite versée (s)
var _hold := 0.0  # action maintenue depuis le dernier coup de seau (s)
var _held_at := 0  # dernière frame physique où elle l'était
var _pour_at := 0  # dernière frame physique où le versement était maintenu
var _yaw := 0.0  # lacet du joueur à l'image d'avant (secousse)
var _swing := 0.0  # rotation (rad) depuis le dernier changement de sens
var _shook := -INF  # instant (s) du dernier aller-retour assez ample


func build(player: Player) -> void:
	p = player
	shape(p.world)
	anim = BucketAnim.new()
	anim.setup(self)
	p.world.add_child.call_deferred(anim)
	visibility_changed.connect(_on_visibility)
	GameState.items_changed.connect(_fill)
	GameState.money_changed.connect(_fill)  # un achat peut agrandir le seau
	_fill()


## Le seau seul, sans joueur ni réserve (vue d'un autre joueur : SpectateHand), au skin porté (tag).
func shape(w: MineFloor, skin := "") -> void:
	BucketModel.build(self, w, skin)


func full() -> bool:
	return room() <= 0


## Places libres, pépites en vol vers le seau déduites.
func room() -> int:
	return GameState.bucket_capacity() - GameState.bucket_count() - (anim.in_flight() if anim else 0)


## Bouche du seau (globale) : là où filent les pépites prises.
func mouth() -> Vector3:
	return to_global(Vector3(0, H / 2, 0))


## Point visé pour l'écope : le sol, un bloc ou une pépite sous le réticule, à portée des mains ; INF sinon.
func aim_point() -> Vector3:
	var hit := p._ray(1 | Fragment.LAYER)
	return hit.position if hit else Vector3.INF


## Pépites à portée d'écope : autour du point visé, dans bucket_reach, les plus proches d'abord.
func reachable() -> Array:
	var at := aim_point()
	if at == Vector3.INF:
		return []
	return p.world.fragments_near(at, GameState.value("bucket_reach"), 64).filter(func(f): return not f in p.held)


## Ce que prendrait un coup d'écope : les bucket_grab plus proches, autant qu'il reste de place (une pépite fusionnée
## qui ne tient plus reste au sol).
func catch() -> Array:
	var left := room()
	var most := int(GameState.value("bucket_grab"))
	var out := []
	for f: Fragment in reachable():
		if out.size() >= most or left <= 0:
			break
		if f.count <= left:
			out.append(f)
			left -= f.count
	return out


## Action secondaire ou E maintenus (Player) : un coup d'écope toutes les bucket_scoop secondes.
func hold(delta: float) -> void:
	var frame := Engine.get_physics_frames()
	_hold = _hold + delta if frame - _held_at <= 1 else 0.0  # le premier coup part à l'appui (scoop)
	_held_at = frame
	if _hold >= float(Economy.data.bucket_scoop):
		_hold = 0.0
		scoop()


## Un coup d'écope ; press : à l'appui (le geste part même à vide, un seau plein le dit).
func scoop(press := false) -> void:
	if pouring or not anim:
		return
	if room() <= 0:
		if press:
			p.world.sfx.at("full", global_position, -6.0)
		return
	var got := catch()
	if got.is_empty() and not press:
		return
	anim.sweep(float(Economy.data.bucket_scoop) * 0.95)
	if got.is_empty():
		return
	var n := 0
	for f: Fragment in got:
		n += f.count
	GameState.journal.record("scoop", "", n)
	p.world.sfx.at("pick", got[0].global_position, -6.0, 0.12)
	anim.take(got)
	if room() <= 0:  # rempli par ce coup-ci, comme le « zap » de l'aspirateur
		p.world.sfx.at("full", global_position, -6.0)


## Action principale (ou E sans rien à prendre), à chaque frame physique où elle est maintenue : le seau se renverse,
## puis les pépites en tombent une à une ; sans elle, il se redresse (_process).
func pour() -> void:
	_pour_at = Engine.get_physics_frames()
	if pouring or GameState.bucket_count() == 0:
		return
	pouring = true
	_yaw = p.rotation.y
	_swing = 0.0
	if GameState.level("bucket_pour") > 0:  # secouer n'y change quelque chose qu'après un achat
		InfoTips.bucket_shake(p.world)
	_next = TIP  # la première tombe une fois le seau renversé
	set_process(true)
	if anim:
		anim.set_process(true)  # secousse du versement
	_move(POUR_AT, POUR, TIP)


## Nouveau mouvement : l'ancien s'arrête où il en est.
func restart() -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	return _tween


## En train de basculer, de se redresser ou d'écoper.
func tilting() -> bool:
	return _tween != null and _tween.is_running()


func _move(pos: Vector3, rot: Vector3, time: float) -> void:
	var tw := restart().set_parallel()
	tw.tween_property(self, "position", pos, time)
	tw.tween_property(self, "rotation", rot, time)


func _process(delta: float) -> void:
	if pouring and Engine.get_physics_frames() - _pour_at > 2:  # action lâchée : il se redresse
		_rest()
		return
	_track_shake()
	_next -= delta
	while pouring and _next <= 0.0:
		_next += 1.0 / rate()
		_spill()


## Débit du versement (pépites/s) : celui de l'amélioration en secouant, sinon à mi-chemin du niveau d'avant (la base
## au niveau 0 : jamais en dessous).
func rate() -> float:
	var lvl := GameState.level("bucket_pour")
	var top := GameState.value("bucket_pour")
	if lvl == 0 or shaking():
		return top
	return (Economy.upgrade_value("bucket_pour", lvl - 1) + top) / 2.0


## Secoué : un aller-retour de la vue d'au moins bucket_shake[0] rad il y a moins de bucket_shake[1] s.
func shaking() -> bool:
	return Time.get_ticks_msec() / 1000.0 - _shook < float(Economy.data.bucket_shake[1])


func _track_shake() -> void:
	var d := wrapf(p.rotation.y - _yaw, -PI, PI)
	_yaw = p.rotation.y
	if absf(d) < 0.0001:
		return
	if _swing != 0.0 and signf(d) != signf(_swing):  # changement de sens : l'aller compte s'il était assez ample
		if absf(_swing) >= float(Economy.data.bucket_shake[0]):
			_shook = Time.get_ticks_msec() / 1000.0
		_swing = 0.0
	_swing += d


func _rest() -> void:
	pouring = false
	set_process(false)
	_move(REST, LOOK, TIP)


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
	if GameState.bucket_count() == 0:
		_rest()


## Rangé : il se redresse d'un coup, ce qui reste dedans y reste, ce qui y volait y entre. Pris en main : les pépites
## tenues à la main y tombent (au sol s'il est plein).
func _on_visibility() -> void:
	if not visible:
		if _tween:
			_tween.kill()
		pouring = false
		set_process(false)
		if anim:
			anim.flush()
		position = REST
		rotation = LOOK
		return
	for f in p.held:
		if f.active and GameState.scoop(f.mat, f.value, f.count):
			f.deactivate()
	p.held.clear()


## Tas : rien sous FROM du seau rempli, puis couche après couche jusqu'au plein, aux couleurs de ce qu'il contient.
func _fill() -> void:
	var colors: Array[Color] = []
	for m in Stash.order(GameState.bucket):
		for k in int(GameState.bucket[m].n):
			colors.append(Economy.color(m))
	var fill := float(colors.size()) / maxi(GameState.bucket_capacity(), 1)
	VacuumGun.light(leds, fill, p.world)
	var shown := ceili(nugs.size() * clampf((fill - FROM) / (1.0 - FROM), 0.0, 1.0))
	for i in nugs.size():
		nugs[i].visible = i < shown
		if i < shown:
			nugs[i].material_override = p.world.material(colors[floori(float(i) / shown * colors.size())])
