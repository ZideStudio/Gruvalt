class_name BossMask
extends RefCounted
## Visages de pépites noires (BossFace) sur les faces du bloc du boss (BossNubs) : posés d'un coup, ou sortant de la
## roche (show avec un délai) et y rentrant (hide). Les pépites au hasard là où passent les traits s'enfoncent quand le
## visage sort, et reviennent quand il rentre.

const SINK := 0.45  # enfoncement (m) : au-delà, plus rien ne dépasse de la roche
const TIME := 0.5  # sortie, ou rentrée (s)
const CLEAR := 1.5  # écart des pépites au hasard aux traits d'un visage, en côtés de pépite

var n: BossNubs
var roots: Array = [null, null, null, null]  # par face de côté : pépites restées en place, chassées, et traits
var _leaving := [false, false, false, false]


func _init(nubs: BossNubs) -> void:
	n = nubs


## Visage posé sur la face f, et qui n'est pas en train de rentrer.
func has(f: int) -> bool:
	return roots[f] != null and not _leaving[f]


## Visage d'humeur kind sur la face f : ses traits évitent les emplacements rouges et dorés (une pépite rouge éteinte
## y tient lieu de trait). Relief : couche 1 posée sur la couche 0. delay négatif : d'un coup ; sinon il sort de la
## roche après ce délai.
func show(f: int, kind: int, grow: float, delay := -1.0) -> void:
	clear(f)
	var size := BossNubs.SIZE
	var marks := []
	for d in BossFace.new(n.half).draw(kind, grow):
		var depth := -size * randf_range(0.1, 0.3) + d.z * size * randf_range(0.5, 0.6)
		var flat: Vector3 = n._on_face(f, d.x, d.y, -size * 0.2)  # à fleur, comme les emplacements : un relief part avec sa base
		if n.used.any(func(u): return u.distance_to(flat) < size * 0.9):
			continue
		marks.append(n._turned(n._on_face(f, d.x, d.y, depth)))
	var keep := []
	var gone := []
	for t in n.plain[f]:
		var hit := marks.any(func(m): return m.origin.distance_to(t.origin) < size * CLEAR)
		(gone if hit else keep).append(t)
	var root := Node3D.new()
	n.add_child(root)
	for xf in [keep, gone, marks]:
		n._multi(xf, root)
	roots[f] = root
	n.sides[f].visible = false
	var out: Node3D = root.get_child(1)
	var features: Node3D = root.get_child(2)
	var deep: Vector3 = -BossNubs.NORMALS[f] * SINK
	if delay < 0.0:
		out.position = deep
		return
	features.position = deep
	var t := root.create_tween().set_parallel()
	t.tween_property(features, "position", Vector3.ZERO, TIME).set_delay(delay).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	t.tween_property(out, "position", deep, TIME).set_delay(delay).set_trans(Tween.TRANS_SINE)


## Le visage de la face f rentre dans la roche, qui retrouve ses pépites au hasard.
func hide(f: int) -> void:
	if not has(f):
		return
	_leaving[f] = true
	var root: Node3D = roots[f]
	var t := root.create_tween().set_parallel()
	t.tween_property(root.get_child(1), "position", Vector3.ZERO, TIME).set_trans(Tween.TRANS_SINE)
	t.tween_property(root.get_child(2), "position", -BossNubs.NORMALS[f] * SINK, TIME).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_IN)
	t.chain().tween_callback(_gone.bind(f, root))


func _gone(f: int, root: Node3D) -> void:
	if roots[f] == root:
		clear(f)


## La face f retrouve d'un coup ses pépites au hasard.
func clear(f: int) -> void:
	if roots[f] != null:
		roots[f].queue_free()
		roots[f] = null
	_leaving[f] = false
	n.sides[f].visible = true
