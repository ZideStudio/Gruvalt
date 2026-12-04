class_name Pickaxe
extends Node3D
## Pioche en main, faite du dessin de son icône (MenuCursor) : manche de bois à poignée sombre, œil plus sombre que
## le fer, fer au dessus plat dont seul le bec plonge, par segments droits, jusqu'à la pointe ; talon court coupé net.
## Coup (attack) : elle recule un peu, puis s'abat, et il porte quand le fer arrive. Rien à frapper ni à utiliser au
## réticule : coup dans le vent, elle va un peu plus loin et siffle.

const REST := -0.12  # inclinaison au repos (rad) ; le geste s'en déduit ailleurs (PlayerShadow, NetFeed, SpectateView)
const AT := Vector3(0.44, -0.36, -0.52)  # la main dans la vue, devant la caméra : pivot du geste
const TURN := Vector3(0, 0.22, 0.06)  # bec tourné vers le réticule, manche penché vers lui comme sur l'icône
const U := 0.021  # mètres par unité du dessin
const THIN := 0.8  # manche et poignée affinés : de près, l'épaisseur du dessin pèse
const EYE_DEPTH := 0.066  # épaisseur de l'œil en travers : un peu plus que le fer et le manche
const BODY := 0.56  # largeur du fer, en part de sa hauteur, tranche par tranche
const CHAMFER := 0.3  # arêtes du fer cassées d'autant (part de sa plus petite demi-dimension)
## Poses du pivot [rotation, position] : repos, recul, abattage (le coup porte), arrêt sur un bloc, élan dans le vent.
const POSE := [Vector3(REST, 0, 0), AT]
const BACK := [Vector3(REST + 0.32, 0, -0.06), AT + Vector3(0.01, 0.03, 0.05)]
const STRIKE := [Vector3(REST - 0.7, 0, 0.1), AT + Vector3(-0.03, -0.03, -0.07)]
const RECOIL := [Vector3(REST - 0.6, 0, 0.08), AT + Vector3(-0.024, -0.022, -0.06)]
const FOLLOW := [Vector3(REST - 0.86, 0, 0.13), AT + Vector3(-0.036, -0.045, -0.08)]
const SWING := [BACK, POSE, RECOIL, STRIKE, FOLLOW]  ## par inclinaison décroissante : le geste (0 à 1) les parcourt
const TIME := 0.3  # geste complet (s), raccourci quand les coups s'enchaînent plus vite : la cadence ne change pas
const CONTACT := 0.32  # part du geste où le fer arrive (après le recul, 0,2)
const WHOOSH_PEAK := 0.2  # pic du sifflement dans son fichier (s), calé sur l'arrivée du fer
const WHOOSH_DB := -12.0

static var _mesh: ArrayMesh

var w: MineFloor
var _model: Node3D
var _tween: Tween
var _impact := Callable()  # coup en route : porte à l'arrivée du fer


func build(world: MineFloor) -> void:
	w = world
	position = AT
	rotation = POSE[0]
	_model = model(w, _color(), Cosmetics.worn("pickaxe"))
	add_child(_model)


## Tête à la couleur de la pioche forgée (achat au terminal, console), le reste au skin porté (Cosmetics).
func refresh() -> void:
	paint(w, _model, _color(), Cosmetics.worn("pickaxe"))
	if is_inside_tree():  # icônes de la pioche : même tête
		get_tree().call_group("pickaxe_icons", "queue_redraw")


static func _color() -> Color:
	return Color.html(Economy.pickaxe(GameState.pickaxe).color)


## Avancée du geste (0 : recul, 1 : élan au plus loin) d'après l'inclinaison du pivot : ce qui passe sur le réseau.
static func gesture_of(rot_x: float) -> float:
	return clampf((BACK[0].x - rot_x) / (BACK[0].x - FOLLOW[0].x), 0.0, 1.0)


## Pose du pivot [rotation, position] d'un geste g (gesture_of), entre les deux poses clés qui l'encadrent.
static func pose_at(g: float) -> Array:
	var x := lerpf(BACK[0].x, FOLLOW[0].x, clampf(g, 0.0, 1.0))
	for i in SWING.size() - 1:
		var a: Array = SWING[i]
		var b: Array = SWING[i + 1]
		if x >= b[0].x:
			var t: float = (a[0].x - x) / (a[0].x - b[0].x)
			return [(a[0] as Vector3).lerp(b[0], t), (a[1] as Vector3).lerp(b[1], t)]
	return FOLLOW


## Abattage d'un geste g (0 au repos ou en recul, 1 : 1,6 rad sous le repos) : le bras des silhouettes (RemoteAvatar).
static func strike_of(g: float) -> float:
	return clampf((REST - lerpf(BACK[0].x, FOLLOW[0].x, g)) / 1.6, 0.0, 1.0)


## Coup de pioche, au rythme du Player (every : écart entre deux coups, s). Sur un bloc visé, ou ce qui se frappe
## (on_hit : Callable qui reçoit le point touché), il porte quand le fer arrive ; sinon il part dans le vent, sauf si
## le réticule vise de quoi interagir (faux : pas de coup).
func attack(hit: Dictionary, every: float) -> bool:
	var body: Object = hit.get("collider")
	if body and (body.has_meta("cell") or body.has_meta("on_hit")):
		var at: Vector3 = hit.position
		var act: Callable = body.get_meta("on_hit", Callable())
		_swing(every, func(): _strike(body, at, act))
		return true
	if _interactive(body) or _interactive(w.player.target) \
			or get_tree().get_nodes_in_group("far_screens").any(func(s): return s.hovering()):
		return false
	_swing(every, Callable())
	return true


## Frappe ce que visait le coup à son départ, s'il est encore là (body sans type : il a pu être libéré entre-temps).
func _strike(body, at: Vector3, act: Callable) -> void:
	if act.is_valid():
		act.call(at)
	elif is_instance_valid(body) and body.has_meta("cell"):
		w.blocks.hit(body, at)
	else:
		return
	w.player.shake(0.25)


## De quoi interagir (pépite, écran, poste, levier, bouton, collecteur) : la pioche n'y frappe pas dans le vent.
static func _interactive(c) -> bool:
	return is_instance_valid(c) and (c is Fragment or c is Collector or c is StorageCollector or c.has_meta("press")
		or c.has_meta("on_press") or c.has_meta("hint") or c.has_method("click") or c.has_method("interact")
		or c.has_method("grab") or c.has_method("hint"))


## Geste : recul, abattage (impact à l'arrivée du fer), arrêt net ou élan dans le vent, retour au repos. Jamais plus
## long que l'écart entre deux coups.
func _swing(every: float, impact: Callable) -> void:
	_land()  # coup précédent encore en route : il porte tout de suite
	_impact = impact
	var air := impact.is_null()
	var d := minf(TIME, every)
	if air:  # sifflement au plus fort quand le fer passe
		w.sfx.at("whoosh", global_position, WHOOSH_DB, 0.12, maxf(WHOOSH_PEAK - d * CONTACT, 0.0))
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_pose(BACK, d * 0.2, Tween.TRANS_SINE, Tween.EASE_OUT)
	_pose(STRIKE, d * (CONTACT - 0.2), Tween.TRANS_QUAD, Tween.EASE_IN)
	_tween.tween_callback(_land)
	_pose(FOLLOW if air else RECOIL, d * 0.1, Tween.TRANS_SINE, Tween.EASE_OUT)
	_pose(POSE, d * (0.9 - CONTACT), Tween.TRANS_SINE, Tween.EASE_IN_OUT)


func _pose(p: Array, time: float, trans: Tween.TransitionType, easing: Tween.EaseType) -> void:
	_tween.tween_property(self, "rotation", p[0], time).set_trans(trans).set_ease(easing)
	_tween.parallel().tween_property(self, "position", p[1], time).set_trans(trans).set_ease(easing)


## Le fer arrive : le coup en route porte.
func _land() -> void:
	var f := _impact
	_impact = Callable()
	if f.is_valid():
		f.call()


## Pioche complète, pivot dans la main : la nôtre, et celle des autres en vue spectateur (tête d'acier, d'origine).
static func model(world: MineFloor, head: Color, skin := "stock") -> Node3D:
	var n := Node3D.new()
	n.rotation = TURN
	var handle := MenuCursor.HANDLE.grow_side(SIDE_BOTTOM, -1.0)  # finit dans la poignée : pas de faces confondues
	_piece(n, handle, handle.size.x * U * THIN, THIN, null).name = "Handle"
	var hilt := MenuCursor.HILT
	_piece(n, hilt, hilt.size.x * U * THIN, THIN, null).name = "Hilt"
	var fer := MeshInstance3D.new()
	fer.name = "Head"
	fer.mesh = _head_mesh()
	n.add_child(fer)
	_piece(n, MenuCursor.EYE, EYE_DEPTH, 1.0, null).name = "Eye"
	paint(world, n, head, skin)
	return n


## Fer et œil à la couleur de la tête ; manche, poignée (et œil, anneaux) aux couleurs du skin (SkinPalettes).
static func paint(world: MineFloor, n: Node3D, head: Color, skin := "stock") -> void:
	var p := SkinPalettes.tool("pickaxe", skin)
	(n.get_node("Head") as MeshInstance3D).material_override = SkinPalettes.flat(world, p, head)
	(n.get_node("Eye") as MeshInstance3D).material_override = SkinPalettes.material(world, p, "pickaxe", "eye") \
		if p.has("eye") else SkinPalettes.flat(world, p, head.darkened(MenuCursor.EYE_SHADE))
	(n.get_node("Handle") as MeshInstance3D).material_override = SkinPalettes.material(world, p, "pickaxe", "handle")
	(n.get_node("Hilt") as MeshInstance3D).material_override = SkinPalettes.material(world, p, "pickaxe", "hilt")
	var old := n.get_node_or_null("Rings")
	if old:
		old.free()
	if p.has("ring"):  # anneaux autour du manche (Néon)
		var rings := Node3D.new()
		rings.name = "Rings"
		n.add_child(rings)
		var h := MenuCursor.HANDLE
		for y in [6.0, 11.0]:
			var r := Rect2(h.position.x - 0.3, y, h.size.x + 0.6, 1.4)
			_piece(rings, r, r.size.x * U * THIN, THIN, SkinPalettes.material(world, p, "pickaxe", "ring"))


## Pavé arrondi d'une pièce du dessin (rectangle r), épais de « across » en travers ; thin affine sa largeur.
static func _piece(n: Node3D, r: Rect2, across: float, thin: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Shapes.rounded_box(Vector3(across, r.size.y * U, r.size.x * U * thin))
	m.position = _at(r.get_center())
	m.material_override = mat
	n.add_child(m)
	return m


## Point du dessin (y vers le bas) dans le repère de la main (milieu de la poignée) : y vers le haut, bec vers -z.
static func _at(p: Vector2) -> Vector3:
	return Vector3(0, (MenuCursor.HILT.get_center().y - p.y) * U, p.x * U)


## Fer, tranche par tranche du talon à la pointe : les points du dessus et du dessous de son contour (MenuCursor.HEAD)
## pris deux à deux. Tranches en rectangles aux arêtes cassées, faces planes : les cassures du bec restent nettes à
## l'ombrage toon.
static func _head_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var h: Array = MenuCursor.HEAD
	var tip := int((h.size() - 1) / 2.0)  # la pointe, au milieu du contour
	var ribs := []
	for k in tip:
		ribs.append(_rib(h[k], h[-1 - k]))
	ribs.append(_rib(h[tip - 1].lerp(h[tip], 0.9), h[tip + 1].lerp(h[tip], 0.9)))  # bout à peine émoussé
	var rings := []
	for r in ribs:
		rings.append(_ring(r))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in ribs.size() - 1:
		var mid: Vector3 = (ribs[k][0] + ribs[k + 1][0]) / 2
		for j in 8:
			var q: Array = [rings[k][j], rings[k][(j + 1) % 8], rings[k + 1][(j + 1) % 8], rings[k + 1][j]]
			var out: Vector3 = (q[0] + q[1] + q[2] + q[3]) / 4 - mid
			_tri(st, q[0], q[1], q[2], out)
			_tri(st, q[0], q[2], q[3], out)
	for e in [[0, 1], [ribs.size() - 1, ribs.size() - 2]]:  # talon coupé net, bout de la pointe
		var c: Vector3 = ribs[e[0]][0]
		for j in 8:
			_tri(st, c, rings[e[0]][j], rings[e[0]][(j + 1) % 8], c - ribs[e[1]][0])
	_mesh = st.commit()
	return _mesh


## Tranche entre un point du dessus et un du dessous : [centre, haut, demi-hauteur, demi-largeur].
static func _rib(top: Vector2, bottom: Vector2) -> Array:
	var a := _at(top)
	var b := _at(bottom)
	var half := a.distance_to(b) / 2
	return [(a + b) / 2, (a - b).normalized(), half, half * BODY]


## Contour d'une tranche : rectangle aux arêtes cassées, huit points dans l'ordre.
static func _ring(r: Array) -> Array:
	var up: Vector3 = r[1]
	var h: float = r[2]
	var s: float = r[3]
	var e := minf(h, s) * CHAMFER
	var ring := []
	for q in [Vector2(s - e, h), Vector2(s, h - e), Vector2(s, e - h), Vector2(s - e, -h), Vector2(e - s, -h),
			Vector2(-s, e - h), Vector2(-s, h - e), Vector2(e - s, h)]:
		ring.append(r[0] + Vector3(q.x, 0, 0) + up * q.y)
	return ring


## Triangle à normale plane, tourné vers out (Godot : faces avant dans le sens horaire vu de l'extérieur).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	var flip := n.dot(out) > 0.0
	st.set_normal(n.normalized() * (1.0 if flip else -1.0))
	for v in ([a, c, b] if flip else [a, b, c]):
		st.add_vertex(v)
