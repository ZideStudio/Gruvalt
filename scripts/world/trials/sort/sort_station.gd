class_name SortStation
extends Node3D
## Poste du tri des déchets (SortTrial), au milieu de la salle, face au grand écran ; le joueur se tient en STAND, vue
## vers +z (sa gauche : +x). Un tapis roulant de droite à gauche : la file des pépites tombe d'un mini-extracteur à droite, la
## première attend au poste d'examen (INSPECT, sous une lampe, cadre rayé), au bout à gauche un mini-collecteur
## l'aspire. Derrière le tapis, face au poste, un brasero (SortFire) ; côté joueur, un vérin qui y pousse la pépite.
## Devant le joueur, un pupitre à deux boutons (métadonnées press / on_press : PlayerUse), vert à gauche (←), rouge à
## droite (↑), flèches en pixels transparents. Tout en pavés, presque droit (un poste de travail : seule exception à la
## règle du mobilier de travers). Le mini-extracteur pend au plafond par sa conduite, rien ne le porte au sol.

const STAND := Vector3(0.0, 0.0, -1.55)  # place du joueur (pieds)
const SLOT := 0.42  # écart entre deux pépites sur le tapis (m)
const SLOTS := 6  # pépites visibles sur le tapis, celle du poste comprise
const INSPECT := 1.0  # x du poste d'examen
const BELT_Y := 0.86  # dessus du tapis
const BELT_W := 0.5
const NUG := 0.26  # côté d'une pépite du tri (plus grosse qu'au jeu : on doit la reconnaître)
const STEP := 0.3  # un pas du tapis (s)
const PUSH := 0.4  # le vérin pousse, la pépite tombe au feu (s)
const SUCK := 0.3  # la pépite file dans la gueule du collecteur (s)
const GREEN := Color(0.2, 0.85, 0.3)
const RED := Color(0.9, 0.12, 0.08)
const FRAME := Color(0.2, 0.21, 0.23)
const BODY := Color(0.33, 0.36, 0.4)
const ARROW := 0.024  # pixel des flèches des boutons (m)
const FEED_Y := 0.62  # bas du mini-extracteur, au-dessus du tapis
const FEED := 0.24  # demi-côté du mini-extracteur
const FEED_H := 0.42  # hauteur de son caisson
const PIPE := 0.16  # côté de sa conduite, jusqu'au plafond

var w: MineFloor
var fire: SortFire
var buttons: Array[StaticBody3D] = []  # vert (garder), rouge (brûler)
var _nugs: Array[MeshInstance3D] = []  # pépites sur le tapis, du poste au mini-extracteur
var _mats := {}
var _tread := Node3D.new()  # lattes du tapis, qui avancent d'un pas
var _ram := Node3D.new()  # tête du vérin
var _ram_z := 0.0
var _mouth := Vector3.ZERO


func build(world: MineFloor, keep: Callable, burn: Callable) -> void:
	w = world
	rotation.y = w.rng.randf_range(-0.015, 0.015)  # presque droit : un poste de travail, pas du mobilier
	position.x = w.rng.randf_range(-0.04, 0.04)
	_belt()
	_collector()
	_piston()
	_desk(keep, burn)
	fire = SortFire.new()
	fire.position = Vector3(INSPECT, 0.0, 0.8)
	fire.rotation.y = 0.012
	add_child(fire)
	fire.build(w)


## Pépite du tri : un cube au matériau du jeu (minerai, rouge ou dorée des boss : NuggetView.material).
func nugget(id: String) -> MeshInstance3D:
	if not _mats.has(id):
		_mats[id] = NuggetView.material(w, id)
	var mi := MeshInstance3D.new()
	mi.mesh = w.cube(NUG)
	mi.material_override = _mats[id]
	mi.rotation.y = w.rng.randf_range(-0.1, 0.1)
	add_child(mi)
	return mi


## Remplit le tapis au départ (au plus SLOTS pépites).
func fill(ids: Array) -> void:
	for id in ids.slice(0, SLOTS):
		_drop(id)


## Vert : le tapis avance, la pépite du poste file dans le collecteur ; next (sinon "") tombe du mini-extracteur.
func keep(next: String) -> void:
	if _nugs.is_empty():
		return
	var n: MeshInstance3D = _nugs.pop_front()
	var t := n.create_tween()
	t.tween_property(n, "position", _mouth, SUCK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(n, "scale", Vector3.ONE * 0.15, SUCK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(n.queue_free)
	w.sfx.at("synth_sell_1", to_global(_mouth), -6.0)
	_advance(next, 0.0)


## Rouge : le vérin pousse la pépite du poste au feu, puis le tapis avance.
func burn(next: String) -> void:
	if _nugs.is_empty():
		return
	var n: MeshInstance3D = _nugs.pop_front()
	var ram := create_tween()
	ram.tween_property(_ram, "position:z", _ram_z + BELT_W + 0.1, PUSH * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ram.tween_property(_ram, "position:z", _ram_z, PUSH * 0.5)
	var into := fire.position + Vector3(0.0, 0.35, 0.0)
	var t := n.create_tween()
	t.tween_property(n, "position:z", BELT_W / 2.0 + 0.2, PUSH * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(n, "position", into, PUSH * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(n, "rotation", n.rotation + Vector3(1.4, 0.0, 0.6), PUSH * 0.6)
	t.tween_callback(func() -> void:
		n.queue_free()
		fire.burst())
	w.sfx.at("synth_piston", to_global(_ram.position), -4.0)
	_advance(next, PUSH * 0.5)


## La pépite au poste, ou null.
func head() -> MeshInstance3D:
	return null if _nugs.is_empty() else _nugs[0]


## Le bouton (0 : vert, 1 : rouge) s'enfonce comme au clic, et fait son effet.
func press(k: int) -> void:
	PlayerUse.press(w.player, buttons[k])


## Toutes les pépites avancent d'un pas après delay s, lattes du tapis comprises ; la nouvelle tombe en bout de file.
func _advance(next: String, delay: float) -> void:
	for i in _nugs.size():
		_nugs[i].create_tween().tween_property(_nugs[i], "position:x", _slot(i), STEP).set_delay(delay) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var t := _tread.create_tween()
	t.tween_property(_tread, "position:x", SLOT, STEP).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(func() -> void: _tread.position.x = 0.0)
	w.sfx.at("synth_belt", to_global(Vector3(0.0, BELT_Y, 0.0)), -6.0)
	if not next.is_empty():
		create_tween().tween_callback(_drop.bind(next)).set_delay(delay + STEP * 0.5)


## Une pépite tombe du mini-extracteur, à la première place libre.
func _drop(id: String) -> void:
	var n := nugget(id)
	var at := Vector3(_slot(_nugs.size()), BELT_Y + NUG / 2.0, 0.0)
	n.position = at + Vector3.UP * FEED_Y  # sort du noir du mini-extracteur
	_nugs.append(n)
	n.create_tween().tween_property(n, "position", at, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _slot(i: int) -> float:
	return INSPECT - SLOT * i


## Tapis : bâti, bande sombre, lattes, rouleaux en bout, mini-extracteur à droite, cadre rayé et lampe au poste
## d'examen.
func _belt() -> void:
	var start := _slot(SLOTS - 1) - 0.4
	var stop := INSPECT + 0.45
	var mid := (start + stop) / 2.0
	var span := stop - start
	var steel := w.surface("steel", FRAME)
	_box(Vector3(span, 0.05, BELT_W), Vector3(mid, BELT_Y - 0.025, 0.0), w.material(Color(0.08, 0.08, 0.09)))
	for s in [-1.0, 1.0]:
		_box(Vector3(span + 0.1, 0.12, 0.05), Vector3(mid, BELT_Y - 0.03, s * (BELT_W / 2.0 + 0.03)), steel)
		for x in [start + 0.1, mid, stop - 0.1]:
			_box(Vector3(0.07, BELT_Y - 0.09, 0.07), Vector3(x, (BELT_Y - 0.09) / 2.0, s * (BELT_W / 2.0 - 0.02)), steel)
	for x in [start - 0.03, stop + 0.03]:  # rouleaux : pavés à pans
		_box(Vector3(0.12, 0.12, BELT_W + 0.02), Vector3(x, BELT_Y - 0.06, 0.0), steel)
	add_child(_tread)
	var slat := w.material(Color(0.2, 0.2, 0.22))
	var x := start + SLOT
	while x < stop - 0.02:
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.box(Vector3(0.035, 0.01, BELT_W - 0.06))
		mi.material_override = slat
		mi.position = Vector3(x - SLOT, BELT_Y + 0.005, 0.0)
		_tread.add_child(mi)
		x += SLOT / 2.0
	_feeder()
	for s in [-1.0, 1.0]:  # cadre rayé du poste
		_box(Vector3(SLOT, 0.03, 0.06), Vector3(INSPECT, BELT_Y + 0.04, s * (BELT_W / 2.0 + 0.03)), w.surface("hazard", Color(1, 1, 1)))
	_box(Vector3(0.06, 0.9, 0.06), Vector3(INSPECT - 0.3, BELT_Y + 0.45, 0.32), steel)  # lampe du poste
	_box(Vector3(0.36, 0.06, 0.2), Vector3(INSPECT - 0.15, BELT_Y + 0.9, 0.2), steel)
	var bulb := MeshInstance3D.new()
	bulb.mesh = Shapes.box(Vector3(0.18, 0.03, 0.1))
	bulb.material_override = w.material(Color(1.0, 0.95, 0.8), true)
	bulb.position = Vector3(INSPECT - 0.05, BELT_Y + 0.86, 0.15)
	add_child(bulb)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.95, 0.85)
	lamp.light_energy = 1.4
	lamp.omni_range = 1.6
	lamp.light_cull_mask = MineFloor.ROOM_LIGHTS
	lamp.position = Vector3(INSPECT, BELT_Y + 0.7, 0.0)
	add_child(lamp)


## Mini-extracteur au-dessus de la dernière place, pendu au plafond par une conduite carrée à colliers : caisson de
## fer, bandeau rayé, vide noir d'où tombent les pépites, trappes toujours grandes ouvertes (Extractor.SWING).
func _feeder() -> void:
	var f := Node3D.new()
	f.position = Vector3(_slot(SLOTS - 1), BELT_Y + FEED_Y, 0.0)
	add_child(f)
	var iron := w.surface("iron", Color(0.22, 0.22, 0.24))
	var steel := w.surface("steel", FRAME)
	var hazard := w.surface("hazard", Color(1, 1, 1))
	var side := FEED * 2.0
	for s in [-1.0, 1.0]:
		_box(Vector3(0.04, FEED_H, side + 0.08), Vector3(s * (FEED + 0.02), FEED_H / 2.0, 0.0), iron, f)
		_box(Vector3(side, FEED_H, 0.04), Vector3(0.0, FEED_H / 2.0, s * (FEED + 0.02)), iron, f)
		_box(Vector3(0.012, 0.1, side + 0.1), Vector3(s * (FEED + 0.046), 0.05, 0.0), hazard, f)
		_box(Vector3(side + 0.1, 0.1, 0.012), Vector3(0.0, 0.05, s * (FEED + 0.046)), hazard, f)
		var hinge := Node3D.new()
		hinge.position.x = s * FEED
		hinge.rotation.z = s * Extractor.SWING
		f.add_child(hinge)
		_box(Vector3(FEED, 0.03, side - 0.02), Vector3(-s * FEED / 2.0, -0.015, 0.0), w.surface("plate", Color(0.3, 0.3, 0.32)), hinge)
	_box(Vector3(side - 0.01, FEED_H - 0.06, side - 0.01), Vector3(0.0, FEED_H / 2.0 + 0.03, 0.0), w.material(Color.BLACK, false, true), f)
	_box(Vector3(side + 0.1, 0.05, side + 0.1), Vector3(0.0, FEED_H + 0.025, 0.0), steel, f)
	var base := FEED_H + 0.05
	var span := MineFloor.HEIGHT - w.level.to_local(f.global_position).y - base
	_box(Vector3(PIPE, span, PIPE), Vector3(0.0, base + span / 2.0, 0.0), iron, f)
	var rings := int(span / 1.2)
	for k in range(1, rings + 1):
		_box(Vector3(PIPE + 0.06, 0.06, PIPE + 0.06), Vector3(0.0, base + span * k / (rings + 1), 0.0), steel, f)
	_box(Vector3(0.4, 0.04, 0.4), Vector3(0.0, base + span - 0.02, 0.0), steel, f)  # platine au plafond


## Mini-collecteur au bout du tapis : caisson, gueule sombre cerclée d'orange vers le tapis, conduite carrée qui monte.
func _collector() -> void:
	var c := Node3D.new()
	c.position = Vector3(INSPECT + 0.85, 0.0, 0.03)
	c.rotation.y = -0.012
	add_child(c)
	_box(Vector3(0.6, 1.25, 0.75), Vector3(0.0, 0.625, 0.0), w.surface("machine", BODY), c)
	_box(Vector3(0.04, 0.34, 0.5), Vector3(-0.3, BELT_Y + 0.12, 0.0), w.material(Color(0.03, 0.03, 0.035)), c)
	var trim := w.material(Color(1.0, 0.5, 0.08))
	for y in [BELT_Y - 0.07, BELT_Y + 0.31]:
		_box(Vector3(0.06, 0.05, 0.58), Vector3(-0.31, y, 0.0), trim, c)
	_box(Vector3(0.2, 2.0, 0.2), Vector3(0.05, 2.25, 0.05), w.surface("steel", FRAME), c)
	_box(Vector3(0.1, 0.06, 0.1), Vector3(0.12, 1.29, -0.22), w.material(Color(0.25, 1.0, 0.35), true), c)
	_mouth = c.position + Vector3(-0.25, BELT_Y + 0.12, 0.0)


## Vérin du poste, côté joueur : corps, tige, tête qui pousse à travers le tapis.
func _piston() -> void:
	var steel := w.surface("steel", FRAME)
	_box(Vector3(0.24, 0.16, 0.3), Vector3(INSPECT, BELT_Y + 0.1, -BELT_W / 2.0 - 0.3), w.surface("machine", BODY))
	_box(Vector3(0.1, BELT_Y, 0.1), Vector3(INSPECT, BELT_Y / 2.0, -BELT_W / 2.0 - 0.3), steel)
	_ram_z = -BELT_W / 2.0 - 0.12
	_ram.position = Vector3(INSPECT, BELT_Y + NUG / 2.0, _ram_z)
	add_child(_ram)
	_box(Vector3(0.3, 0.2, 0.05), Vector3.ZERO, w.surface("hazard", Color(1, 1, 1)), _ram)
	_box(Vector3(0.05, 0.05, 0.5), Vector3(0.0, 0.0, -0.27), steel, _ram)


## Pupitre incliné vers le joueur : vert à gauche, rouge à droite.
func _desk(keep: Callable, burn: Callable) -> void:
	var desk := Node3D.new()
	desk.position = Vector3(0.05, 0.0, -0.92)
	desk.rotation.y = 0.015
	add_child(desk)
	_box(Vector3(0.9, 0.88, 0.34), Vector3(0.0, 0.44, 0.0), w.surface("machine", BODY), desk)
	var plate := Node3D.new()
	plate.position = Vector3(0.0, 0.92, 0.0)
	plate.rotation.x = -0.4  # le dessus regarde le joueur
	desk.add_child(plate)
	_box(Vector3(1.0, 0.06, 0.44), Vector3.ZERO, w.surface("steel", FRAME), plate)
	for k in 2:
		var x := 0.24 if k == 0 else -0.24
		_box(Vector3(0.26, 0.04, 0.26), Vector3(x, 0.05, 0.0), w.material(Color(0.05, 0.05, 0.06)), plate)
		var b := _box(Vector3(0.18, 0.06, 0.18), Vector3(x, 0.09, 0.0), w.material(GREEN if k == 0 else RED, true), plate)
		b.set_meta("press", "sort")
		b.set_meta("on_press", keep if k == 0 else burn)
		b.set_meta("hint", "HINT_SORT_KEEP" if k == 0 else "HINT_SORT_BURN")
		b.set_meta("out", Vector3.UP)
		_arrow(b, Vector2(1, 0) if k == 0 else Vector2(0, 1))
		buttons.append(b)


## Flèche en pixels transparents sur le bouton, vers dir (x : gauche du joueur, y : vers le tapis).
func _arrow(b: Node3D, dir: Vector2) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 0.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var across := Vector2(-dir.y, dir.x)
	var cells := [Vector2(1, 1), Vector2(1, -1), Vector2(0, 2), Vector2(0, -2)]
	for a in range(-2, 3):
		cells.append(Vector2(a, 0))
	for c: Vector2 in cells:
		var p: Vector2 = (dir * c.x + across * c.y) * ARROW
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.box(Vector3(ARROW, 0.004, ARROW))
		mi.material_override = m
		mi.position = Vector3(p.x, 0.032, p.y)
		b.add_child(mi)


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = self) -> StaticBody3D:
	return w.box(parent, size, pos, mat)
