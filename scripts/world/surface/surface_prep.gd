class_name SurfacePrep
extends Node
## Paysage du 0 (Surface) préparé avant d'y monter, par tranches de quelques millisecondes par image (tick) : dès
## l'arrivée au -1, sans que rien ne saccade (CALM), plus vite une fois le 0 demandé à l'ascenseur (HURRY), d'une traite
## s'il n'y en a pas (console). Hors de l'arbre : les deux mondes (vrai paysage et cratère vert des vitres :
## SurfaceNature, avec leurs nuages : SurfaceSky) et la forme du sol qu'on foule (SurfaceGround.shape). Surface n'a
## plus qu'à les accrocher (take). Rien n'y dépend de la partie (mêmes graines) : une préparation sert à la prochaine
## montée, quand qu'elle vienne ; prise, la suivante se refait au prochain passage au -1.

signal done

const CALM := 2.0  # ms par image, en jouant au -1
const HURRY := 5.0  # ms par image, le 0 demandé
const NODE := "SurfacePrep"

var w: MineFloor
var budget := CALM  # ms par image ; INF : d'une traite
var finished := false
var land: SurfaceNature  # vrai paysage (land.root : ses nœuds)
var green: SurfaceNature  # cratère vert des vitres
var land_sky: SurfaceSky
var green_sky: SurfaceSky
var shape: ConcavePolygonShape3D  # sol qu'on foule, troncs et grosses pierres compris
var _since := 0
var _roots: Array[Node3D] = [Node3D.new(), Node3D.new()]  # vrai paysage, cratère vert : hors de l'arbre jusqu'à take


## La préparation en cours ou prête (une seule), sinon une nouvelle ; ms : son allure, jamais ralentie.
static func start(world: MineFloor, ms := CALM) -> SurfacePrep:
	var p := world.get_node_or_null(NODE) as SurfacePrep
	if p == null:
		p = SurfacePrep.new()
		p.name = NODE
		p.w = world
		p.budget = ms
		world.add_child(p)
		p._run()
	p.budget = maxf(p.budget, ms)
	return p


## Une tranche de plus : au-delà du budget de l'image, la suite à la prochaine.
func tick() -> void:
	if (Time.get_ticks_usec() - _since) / 1000.0 >= budget and is_inside_tree():
		await get_tree().process_frame
		_since = Time.get_ticks_usec()


func _run() -> void:
	_since = Time.get_ticks_usec()
	land = await SurfaceNature.build(w, _roots[0], false, self)
	land_sky = SurfaceSky.build(land.root, false)
	await tick()
	shape = await SurfaceGround.shape(land, self)
	green = await SurfaceNature.build(w, _roots[1], true, self)
	green_sky = SurfaceSky.build(green.root, true)
	finished = true
	done.emit()


## Prête : retirée du monde, ses nœuds passent à Surface (land.root, green.root) ; la suivante se refera.
func take() -> void:
	_roots.clear()  # ils sont à Surface désormais
	w.remove_child(self)
	queue_free()


## Jamais prise (fin de partie) : ses nœuds, hors de l'arbre, partent avec elle.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	for r in _roots:
		if is_instance_valid(r) and not r.is_inside_tree() and r.get_parent() == null:
			r.free()
