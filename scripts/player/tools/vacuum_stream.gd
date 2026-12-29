class_name VacuumStream
extends RefCounted
## Aspiration de l'aspistolet, tenable avec des milliers de pépites au sol : le cône n'est relevé que toutes les SCAN
## frames physiques (les plus proches d'abord, par tranches de distance, sans tri) ; entre deux, seules les pépites
## prises (le flot, au plus STREAM) sont tirées vers la buse. Prises, elles traversent les autres (Fragment.tow) ;
## relâchées (aspiration lâchée, sac plein), elles redeviennent ordinaires.

const SCAN := 6  # frames physiques entre deux relevés du cône
const STREAM := 700  # pépites tirées à la fois, au plus : de quoi voir la salle entière filer vers la buse
const QUERY := 2048  # pépites relevées dans la boîte du cône, au plus
const BIN := 0.5  # tranches de distance (m) : les plus proches d'abord
const STORE := 0.5  # à cette distance de la buse, elle entre dans le sac (m)
const JIGGLE := 0.3  # chance, à chaque relevé, qu'une pépite sans place dans le sac frémisse

var v: VacuumGun
var towed: Array[Fragment] = []
var _scan := 0
var _heard := 0  # frame du dernier « pick » : un seul par frame


func _init(gun: VacuumGun) -> void:
	v = gun


## À chaque frame physique d'aspiration.
func tick() -> void:
	var p := v.p
	var fwd := -p.cam.global_basis.z
	var tip := p.cam.global_position + fwd * 0.5
	_scan -= 1
	if _scan <= 0:
		_scan = SCAN
		_rescan(tip, fwd)
	var pull := GameState.value("suction") * p.world.bonuses.mult("vacuum")
	var frame := Engine.get_physics_frames()
	for k in range(towed.size() - 1, -1, -1):
		var f := towed[k]
		if not f.active or f in p.held:
			towed.remove_at(k)
			continue
		var to := tip - f.global_position
		if to.length_squared() < STORE * STORE and GameState.store(f.mat, f.value, f.count):
			if frame != _heard:
				_heard = frame
				p.world.sfx.at("pick", f.global_position, -10.0, 0.15)
			towed.remove_at(k)
			f.deactivate()
			continue
		f.linear_velocity = to.normalized() * pull
		f.claimed = frame  # le collecteur la laisse à l'aspirateur


## Aspiration lâchée : le flot retombe, chaque pépite redevient ordinaire.
func release() -> void:
	for f in towed:
		f.tow(false)
	towed.clear()
	_scan = 0


## Relevé du cône : les pépites qui tiennent encore dans le sac rejoignent le flot, les plus proches d'abord ; les autres
## frémissent à peine. Sac plein : le flot retombe.
func _rescan(tip: Vector3, fwd: Vector3) -> void:
	var p := v.p
	var reach := GameState.value("range") * p.world.bonuses.mult("vacuum")
	var room := (GameState.bag_capacity() - GameState.bag_count()) * GameState.fuse() - towed.size()
	if GameState.overfill:
		room = STREAM
	if GameState.bag_full():
		release()
		_scan = SCAN
		room = 0
	var lift := p.world.elevator
	var shut := lift.glass_shut()  # rien n'est aspiré au travers de la porte vitrée fermée
	var inside := lift.in_cabin(p.cam.global_position)
	var side := maxf(reach * sqrt(1.0 - VacuumGun.CONE * VacuumGun.CONE) / VacuumGun.CONE, 0.5)  # demi-largeur à la base
	var bins := []
	bins.resize(ceili(reach / BIN) + 1)
	for i in bins.size():
		bins[i] = []
	var frame := Engine.get_physics_frames()
	for f in p.world.frags.in_box(tip + fwd * (reach - 0.5) / 2.0, Vector3(side, side, (reach + 0.5) / 2.0),
			p.cam.global_basis, QUERY):
		if f in p.held:
			continue
		if shut and lift.in_cabin(f.global_position) != inside:
			if frame - f.claimed < 3:  # lancée juste avant la fermeture : elle ne passe pas
				f.linear_velocity = Vector3.ZERO
			continue
		var to := f.global_position - tip
		var d := to.length()
		if d < STORE or (d < reach and fwd.dot(to / d) > VacuumGun.CONE):
			bins[mini(int(d / BIN), bins.size() - 1)].append(f)
	var take := mini(room, STREAM - towed.size())
	for bin in bins:
		for f in bin:
			if take > 0:
				take -= 1
				f.tow(true)
				towed.append(f)
			elif randf() < JIGGLE and f.linear_velocity.length_squared() < 0.05:  # pas de place : un frémissement
				f.linear_velocity += Vector3(randf_range(-0.3, 0.3), randf_range(0.4, 0.8), randf_range(-0.3, 0.3))
