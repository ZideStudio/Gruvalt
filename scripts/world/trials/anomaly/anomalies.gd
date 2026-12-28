class_name Anomalies
extends RefCounted
## Catalogue de « Trouvez l'anomalie » (AnomalyTrial) : chaque anomalie change le décor de la salle (mobilier nommé
## par RoomBuilder) et dit où cliquer pour la trouver (zones : AABB en coordonnées de l'étage, élargies) ; restore()
## remet tout comme avant. Faciles : un meuble en moins, un tas de blocs en trop, une couverture ou un tapis d'une
## autre couleur. Difficiles : meubles échangés en miroir, bouton d'appel déplacé ou d'une autre couleur, EXIT à
## l'envers, oreiller au pied du lit, caméra bloquée contre le mur, micro-ondes trop grand. D'autres encore (meubles
## renversés, fenêtres, plafond, murs, portes) : AnomalyDecor.

const EASY := ["gone_bed", "gone_toilet", "gone_slot", "gone_kitchen", "pile", "blanket", "carpet",
	"float_block", "bed_up", "toilet_side", "slot_back", "window_wall", "strip_red", "roombot_bed"]
const HARD := ["swap_sides", "swap_corners", "call_side", "call_color", "exit_mirror", "pillow", "cam", "big_oven",
	"floor_number", "exit_off", "door_ajar", "oven_open", "small_collector", "double_cam", "grey_wall", "window_clear"]
## Ce que touche chaque anomalie : deux anomalies d'une même épreuve ne touchent jamais la même chose.
const TOUCH := {"gone_bed": ["Bed"], "blanket": ["Bed"], "pillow": ["Bed"], "swap_corners": ["Bed", "Toilet"],
	"gone_toilet": ["Toilet"], "gone_slot": ["SlotMachine"], "gone_kitchen": ["Microwave", "WaterTap"],
	"swap_sides": ["Microwave", "WaterTap", "SlotMachine"], "big_oven": ["Microwave"], "call_side": ["CallButton"],
	"call_color": ["CallButton"], "exit_mirror": ["ExitSign"], "cam": ["Cam"], "pile": ["Pile"], "carpet": ["Carpet"],
	"float_block": ["Grid"], "bed_up": ["Bed"], "toilet_side": ["Toilet"], "slot_back": ["SlotMachine"],
	"window_wall": ["Window"], "window_clear": ["Window"], "strip_red": ["Strip"], "roombot_bed": ["Bed"],
	"floor_number": ["FloorNumber"], "exit_off": ["ExitSign"], "door_ajar": ["Doors"], "oven_open": ["Microwave"],
	"small_collector": ["Collector"], "double_cam": ["Cam"], "grey_wall": ["Wall"]}
const GROW := 0.4  # marge des zones (m) : on vise à peu près
const RED := Color(0.75, 0.06, 0.05)
const GREEN := Color(0.2, 0.85, 0.3)
const CARPETS := [Color(0.08, 0.38, 0.12), Color(0.36, 0.08, 0.45)]  # vert, violet
## Descriptif de chaque anomalie, pour la console de debug seulement (AnomalyTrial, épreuve perdue).
const DEV := {"gone_bed": "le lit a disparu", "gone_toilet": "les toilettes ont disparu",
	"gone_slot": "la machine à sous a disparu", "gone_kitchen": "le micro-ondes et le robinet ont disparu",
	"pile": "un tas de blocs en trop contre un mur", "blanket": "la couverture du lit est rouge",
	"carpet": "le tapis a changé de couleur", "swap_sides": "micro-ondes, robinet et machine à sous échangés de côté",
	"swap_corners": "le lit et les toilettes échangés de coin", "call_side": "le bouton d'appel est de l'autre côté de la porte",
	"call_color": "le bouton d'appel est vert", "exit_mirror": "le panneau EXIT est à l'envers",
	"pillow": "l'oreiller est au pied du lit", "cam": "une caméra est tournée vers le mur, éteinte",
	"big_oven": "le micro-ondes est trop grand", "float_block": "un bloc flotte au-dessus de la grille",
	"bed_up": "le lit est dressé contre le mur", "toilet_side": "les toilettes sont renversées",
	"slot_back": "la machine à sous est tournée face au mur", "window_wall": "une fenêtre est murée",
	"strip_red": "un bandeau du plafond est rouge", "roombot_bed": "un Roombot de trop sur le lit",
	"floor_number": "le numéro d'étage peint au mur est faux", "exit_off": "le panneau EXIT est éteint",
	"door_ajar": "la porte palière est entrouverte", "oven_open": "la porte du micro-ondes a changé",
	"small_collector": "le collecteur est plus petit", "double_cam": "une caméra en double au-dessus de la borne",
	"grey_wall": "un pan de mur d'une autre teinte", "window_clear": "une fenêtre est propre"}

var w: MineFloor
var host: Node3D  # l'épreuve : ce qu'on ajoute (tas de blocs) en dépend
var share: TrialShare  # son hasard : les mêmes anomalies chez tous en épreuve commune
var _undo: Array[Callable] = []
var _used := {}  # ce qui est déjà touché


func _init(world: MineFloor, trial: Node3D) -> void:
	w = world
	host = trial
	share = trial.share if trial is RoomTrial else TrialShare.new()


## count anomalies, dont hard difficiles ; renvoie, pour chacune, {id, zones}.
func pick(count: int, hard: int) -> Array:
	var out := []
	for pool in [HARD, EASY]:
		var ids: Array = pool.duplicate()
		share.mix(ids)
		var want := hard if pool == HARD else count - out.size()
		for id in ids:
			if want <= 0:
				break
			if TOUCH[id].any(func(t): return _used.has(t)):
				continue
			var zones := apply(id)
			if not zones.is_empty():
				out.append({"id": id, "zones": zones})
				want -= 1
				for t in TOUCH[id]:
					_used[t] = true
	return out


## Pose l'anomalie id ; ses zones, vides si elle n'a pas lieu d'être ici (rien de changé alors).
func apply(id: String) -> Array[AABB]:
	match id:
		"gone_bed":
			return _gone(["Bed"])
		"gone_toilet":
			return _gone(["Toilet"])
		"gone_slot":
			return _gone(["SlotMachine"])
		"gone_kitchen":
			return _gone(["Microwave", "WaterTap"])
		"pile":
			return _pile()
		"blanket":
			return _recolor(_node("Bed/Blanket"), w.surface("fabric", RED), _node("Bed"))
		"carpet":
			return _carpet()
		"swap_sides":
			return _mirror(["Microwave", "WaterTap", "SlotMachine"])
		"swap_corners":
			return _mirror(["Bed", "Toilet"])
		"call_side":
			var call := w.call_button
			if not is_instance_valid(call):
				return []
			var before := box(w.level, call)
			_keep(call)
			call.position.x = -call.position.x
			return [before, box(w.level, call)]
		"call_color":
			return _recolor(w.call_button, w.material(GREEN, true))
		"exit_mirror":
			var sign := _node("ExitSign")
			if sign == null:
				return []
			var label := sign.find_children("*", "Label3D", true, false)
			if label.is_empty():
				return []
			_keep(label[0])
			label[0].scale.x = -1.0
			return [box(w.level, sign)]
		"pillow":
			var pillow := _node("Bed/Pillow")
			if pillow == null:
				return []
			_keep(pillow)
			pillow.position.z = -pillow.position.z
			pillow.rotation.y += PI
			return [box(w.level, _node("Bed"))]
		"cam":
			var cams: Array = w.cams.room_cams()
			if cams.is_empty():
				return []
			var cam: SecurityCam = share.any(cams)
			cam.jam(true)
			_undo.append(func():
				if is_instance_valid(cam):
					cam.jam(false))
			return [box(w.level, cam)]
		"big_oven":
			var oven := _node("Microwave")
			if oven == null:
				return []
			_keep(oven)
			oven.scale *= 1.3
			return [box(w.level, oven)]
	return AnomalyDecor.apply(self, id)


## Tout remis en place, dans l'ordre inverse.
func restore() -> void:
	for k in range(_undo.size() - 1, -1, -1):
		_undo[k].call()
	_undo.clear()
	_used.clear()


## Annulation ajoutée à la pile (rejouée à l'envers par restore).
func undo(f: Callable) -> void:
	_undo.append(f)


func _node(path: String) -> Node3D:
	return w.level.get_node_or_null(path) as Node3D


## Transform d'origine gardé, rendu à la fin.
func _keep(n: Node3D) -> void:
	var t := n.transform
	_undo.append(func():
		if is_instance_valid(n):
			n.transform = t)


## Meubles disparus : cachés et hors du monde physique (ni collision ni process) ; la zone est leur place.
func _gone(names: Array) -> Array[AABB]:
	var zones: Array[AABB] = []
	for name in names:
		var n := _node(name)
		if n == null:
			continue
		zones.append(box(w.level, n))
		n.visible = false
		n.process_mode = Node.PROCESS_MODE_DISABLED
		_undo.append(func():
			if is_instance_valid(n):
				n.visible = true
				n.process_mode = Node.PROCESS_MODE_INHERIT)
	return zones


## Meubles passés de l'autre côté de la salle (x → -x, orientation en miroir) : on clique l'un ou l'autre.
func _mirror(names: Array) -> Array[AABB]:
	var zones: Array[AABB] = []
	for name in names:
		var n := _node(name)
		if n == null:
			continue
		_keep(n)
		n.position.x = -n.position.x
		n.rotation.y = -n.rotation.y
		zones.append(box(w.level, n))
	return zones


## Maillage(s) de target d'un autre matériau ; zone : celle de area (sinon de target).
func _recolor(target: Node3D, mat: Material, area: Node3D = null) -> Array[AABB]:
	if target == null or not is_instance_valid(target):
		return []
	for mi: MeshInstance3D in target.find_children("*", "MeshInstance3D", true, false):
		var old := mi.material_override
		mi.material_override = mat
		_undo.append(func():
			if is_instance_valid(mi):
				mi.material_override = old)
	return [box(w.level, area if area else target)]


## Le tapis (s'il y en a un), refait d'une autre couleur.
func _carpet() -> Array[AABB]:
	var old := _node("Carpet")
	if old == null:
		return []
	var f := w.level_floor
	var copy := Carpet.build(w, f, FloorLights.marks(f), MineFloor.ROOM_HALF, share.any(CARPETS))
	if copy == null:
		return []
	old.visible = false
	_undo.append(func():
		if is_instance_valid(copy):
			copy.queue_free()
		if is_instance_valid(old):
			old.visible = true)
	return [box(w.level, copy)]


## Un tas de blocs de pierre qui n'a rien à faire là, contre un mur latéral, là où le sol est libre.
func _pile() -> Array[AABB]:
	var r := MineFloor.ROOM_HALF
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 2.2, 2.4)
	q.shape = shape
	q.collision_mask = 1
	for attempt in 20:
		var p := Vector3(signf(share.rng.randf() - 0.5) * (r - 2.0), 0, share.rng.randf_range(-r * 0.6, r * 0.6))
		q.transform = Transform3D(Basis(), w.level.to_global(p + Vector3.UP * 1.2))
		if not host.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			continue
		var pile := Node3D.new()
		pile.position = p
		pile.rotation.y = share.rng.randf_range(-0.3, 0.3)
		host.add_child(pile)
		for at in [Vector3(-0.5, 0.5, -0.5), Vector3(0.55, 0.5, -0.45), Vector3(0.0, 0.5, 0.55), Vector3(0.05, 1.5, -0.1)]:
			var body := w.box(pile, Vector3.ONE * MineFloor.CELL, at, w.surface("rock", MineFloor.GREY))
			body.rotation.y = share.rng.randf_range(-0.15, 0.15)
		_undo.append(func():
			if is_instance_valid(pile):
				pile.queue_free())
		return [box(w.level, pile)]
	return []


## Boîte des maillages de node (lampes exclues), en coordonnées de level, élargie de GROW.
static func box(level: Node3D, node: Node3D) -> AABB:
	var inv := level.global_transform.affine_inverse()
	var out := AABB(level.to_local(node.global_position), Vector3.ZERO)
	var parts: Array = node.find_children("*", "VisualInstance3D", true, false)
	if node is VisualInstance3D:
		parts.append(node)
	for vi: VisualInstance3D in parts:
		if vi is Light3D or not vi.is_visible_in_tree():
			continue
		out = out.merge((inv * vi.global_transform) * vi.get_aabb())
	return out.grow(GROW)
