class_name SortStation
extends Node3D
## Poste du tri des déchets (SortTrial), au milieu de la salle, face au grand écran ; le joueur se tient en STAND, vue
## vers +z (sa gauche : +x). Un tapis roulant de droite à gauche : la file des pépites tombe d'un mini-extracteur à droite, la
## première attend au poste d'examen (INSPECT, sous une lampe, cadre rayé), au bout à gauche un mini-collecteur
## l'aspire. Derrière le tapis, face au poste, un brasero (SortFire) ; côté joueur, un vérin qui y pousse la pépite.
## Devant le joueur, un pupitre à deux boutons (métadonnées press / on_press : PlayerUse), vert à gauche (←), rouge à
## droite (↑), flèches en pixels transparents. Tout en pavés, presque droit (un poste de travail : seule exception à la
## règle du mobilier de travers ; placé par SortRing). Le mini-extracteur pend au plafond par sa conduite, rien ne le
## porte au sol. Décor : SortParts. Poste d'un autre joueur (remote, tri en rond) : boutons sans effet, sons plus bas,
## ses appuis rejoués (keep, burn) par SortRing. Erreur (wait) : le tapis attend en plus, la lampe du poste clignote
## en rouge le temps de l'attente (alarm), chez nous comme aux postes des autres.

const STAND := Vector3(0.0, 0.0, -1.55)  # place du joueur (pieds)
const SLOT := 0.42  # écart entre deux pépites sur le tapis (m)
const SLOTS := 6  # pépites visibles sur le tapis, celle du poste comprise
const INSPECT := 1.0  # x du poste d'examen
const BELT_Y := 0.86  # dessus du tapis
const BELT_W := 0.5
const NUG := 0.26  # côté d'une pépite du tri (plus grosse qu'au jeu : on doit la reconnaître)
const STEP := 0.22  # un pas du tapis (s)
const CLEAR := 0.08  # la pépite quitte le poste avant que le tapis n'avance, au vert comme au rouge (s)
const CYCLE := CLEAR + STEP  ## temps d'un tri, le même pour les deux boutons : le tempo ne change pas
const PUSH := 0.3  # la pépite poussée tombe au feu (s), sans retenir le tapis
const BACK := 0.12  # le vérin rentre, avant que la pépite suivante n'arrive au poste (s)
const SUCK := 0.2  # la pépite file dans la gueule du collecteur (s)
const GREEN := Color(0.2, 0.85, 0.3)
const RED := Color(0.9, 0.12, 0.08)
const FRAME := Color(0.2, 0.21, 0.23)
const BODY := Color(0.33, 0.36, 0.4)
const ARROW := 0.024  # pixel des flèches des boutons (m)
const FEED_Y := 0.62  # bas du mini-extracteur, au-dessus du tapis
const FEED := 0.24  # demi-côté du mini-extracteur
const FEED_H := 0.42  # hauteur de son caisson
const PIPE := 0.16  # côté de sa conduite, jusqu'au plafond
const REMOTE_DB := -10.0  ## sons du poste d'un autre joueur
const BULB := Color(1.0, 0.95, 0.8)  # ampoule de la lampe du poste
const LAMP := Color(1.0, 0.95, 0.85)  # sa lumière
const ALARM := Color(1.0, 0.08, 0.05)  # rouge d'une erreur
const BLINK := 0.12  # demi-période du clignotement rouge (s)
const ALARM_MIN := 0.84  # il clignote au moins tant (s), même si l'attente est plus courte
const DROP := 0.12  # chute d'une pépite du mini-extracteur au tapis (s)
const FLASH := Vector2(4.0, 3.0)  # lumière rouge d'une erreur (énergie, portée en m), à notre poste
const FLASH_FAR := Vector2(16.0, 7.0)  # au poste d'un autre : exagérée, qu'on la voie d'un bout à l'autre du rond
const FLASH_BULB := 3.0  # ampoule grossie au poste d'un autre, le temps du rouge

var w: MineFloor
var fire: SortFire
var buttons: Array[StaticBody3D] = []  # vert (garder), rouge (brûler)
var tread := Node3D.new()  ## lattes du tapis, qui avancent d'un pas (SortParts.belt)
var bulb: MeshInstance3D  ## ampoule de la lampe du poste (SortParts.belt)
var lamp: OmniLight3D  ## sa lumière
var _nugs: Array[MeshInstance3D] = []  # pépites sur le tapis, du poste au mini-extracteur
var _mats := {}
var _ram := Node3D.new()  # tête du vérin
var _ram_z := 0.0
var _mouth := Vector3.ZERO
var _quiet := 0.0  # dB de moins (poste d'un autre)
var _alarm := 0.0  # clignotement rouge restant (s)
var _lit: Material  # matériau normal de l'ampoule
var _flash := OmniLight3D.new()  # lumière rouge d'une erreur, en tout niveau de graphismes (allumée le temps du rouge)
var _remote := false


## Bâtit le poste là où il est placé ; remote : celui d'un autre joueur (boutons sans effet, keep et burn vides).
func build(world: MineFloor, keep: Callable, burn: Callable, remote := false) -> void:
	w = world
	_quiet = REMOTE_DB if remote else 0.0
	SortParts.belt(self, remote)
	_mouth = SortParts.collector(self)
	_piston()
	_desk(keep, burn, remote)
	fire = SortFire.new()
	fire.position = Vector3(INSPECT, 0.0, 0.8)
	fire.rotation.y = 0.012
	add_child(fire)
	fire.build(w, remote)
	_lit = bulb.material_override
	_remote = remote
	var f := FLASH_FAR if remote else FLASH
	_flash.light_color = ALARM
	_flash.light_energy = f.x
	_flash.omni_range = f.y
	_flash.light_cull_mask = MineFloor.ROOM_LIGHTS
	_flash.position = bulb.position + Vector3(0.0, -0.15, 0.0)
	_flash.visible = false
	add_child(_flash)
	set_process(false)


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


## Vert : le tapis avance, la pépite du poste file dans le collecteur ; next (sinon "") tombe du mini-extracteur ;
## wait : attente en plus d'une erreur (le tapis avance plus tard, la lampe clignote en rouge).
func keep(next: String, wait := 0.0) -> void:
	if _nugs.is_empty():
		return
	var n: MeshInstance3D = _nugs.pop_front()
	var t := n.create_tween()
	t.tween_property(n, "position", _mouth, SUCK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(n, "scale", Vector3.ONE * 0.15, SUCK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(n.queue_free)
	w.sfx.at("synth_sell_1", to_global(_mouth), -6.0 + _quiet)
	_advance(next, CLEAR, wait)


## Rouge : le vérin pousse la pépite du poste au feu ; le tapis avance au même instant qu'au vert (CLEAR), pendant
## qu'elle tombe ; wait : comme keep.
func burn(next: String, wait := 0.0) -> void:
	if _nugs.is_empty():
		return
	var n: MeshInstance3D = _nugs.pop_front()
	var ram := create_tween()
	ram.tween_property(_ram, "position:z", _ram_z + BELT_W + 0.1, CLEAR).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ram.tween_property(_ram, "position:z", _ram_z, BACK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var into := fire.position + Vector3(0.0, 0.35, 0.0)
	var t := n.create_tween()
	t.tween_property(n, "position:z", BELT_W / 2.0 + 0.2, CLEAR).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(n, "position", into, PUSH * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(n, "rotation", n.rotation + Vector3(1.4, 0.0, 0.6), PUSH * 0.6)
	t.tween_callback(func() -> void:
		n.queue_free()
		fire.burst())
	w.sfx.at("synth_piston", to_global(_ram.position), -4.0 + _quiet)
	_advance(next, CLEAR, wait)


## Erreur : la lampe du poste clignote en rouge pendant time s, puis revient.
func alarm(time: float) -> void:
	_alarm = time
	set_process(true)


func _process(delta: float) -> void:
	_alarm = maxf(_alarm - delta, 0.0)
	var red := _alarm > 0.0 and fmod(_alarm, BLINK * 2.0) >= BLINK
	bulb.material_override = w.material(ALARM, true) if red else _lit
	lamp.light_color = ALARM if red else LAMP
	_flash.visible = red
	bulb.scale = Vector3.ONE * (FLASH_BULB if red and _remote else 1.0)
	if _alarm <= 0.0:
		set_process(false)


## La pépite au poste, ou null.
func head() -> MeshInstance3D:
	return null if _nugs.is_empty() else _nugs[0]


## Le bouton (0 : vert, 1 : rouge) s'enfonce comme au clic, et fait son effet.
func press(k: int) -> void:
	PlayerUse.press(w.player, buttons[k])


## Le bouton k s'enfonce seulement (appui d'un autre joueur, rejoué à son poste).
func sink(k: int) -> void:
	PlayerUse.push(buttons[k])


## Toutes les pépites avancent d'un pas après delay s, lattes du tapis comprises ; la nouvelle tombe en bout de file.
func _advance(next: String, delay: float, wait := 0.0) -> void:
	if wait > 0.0:
		alarm(maxf(CYCLE + wait, ALARM_MIN))
	delay += wait
	for i in _nugs.size():
		_nugs[i].create_tween().tween_property(_nugs[i], "position:x", slot(i), STEP).set_delay(delay) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var t := tread.create_tween()
	t.tween_property(tread, "position:x", SLOT, STEP).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(func() -> void: tread.position.x = 0.0)
	var hum := func() -> void: w.sfx.at("synth_belt", to_global(Vector3(0.0, BELT_Y, 0.0)), -6.0 + _quiet)
	if wait > 0.0:  # le tapis attend : il ronfle quand il repart
		create_tween().tween_callback(hum).set_delay(wait)
	else:
		hum.call()
	if not next.is_empty():
		create_tween().tween_callback(_drop.bind(next)).set_delay(delay + STEP * 0.5)


## Une pépite tombe du mini-extracteur, à la première place libre.
func _drop(id: String) -> void:
	var n := nugget(id)
	var at := Vector3(slot(_nugs.size()), BELT_Y + NUG / 2.0, 0.0)
	n.position = at + Vector3.UP * FEED_Y  # sort du noir du mini-extracteur
	_nugs.append(n)
	# la hauteur seule : le tapis qui repart l'emporte pendant qu'elle tombe
	n.create_tween().tween_property(n, "position:y", at.y, DROP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## x de la place i sur le tapis (0 : le poste d'examen).
func slot(i: int) -> float:
	return INSPECT - SLOT * i


## Vérin du poste, côté joueur : corps, tige, tête qui pousse à travers le tapis.
func _piston() -> void:
	var steel := w.surface("steel", FRAME)
	box(Vector3(0.24, 0.16, 0.3), Vector3(INSPECT, BELT_Y + 0.1, -BELT_W / 2.0 - 0.3), w.surface("machine", BODY))
	box(Vector3(0.1, BELT_Y, 0.1), Vector3(INSPECT, BELT_Y / 2.0, -BELT_W / 2.0 - 0.3), steel)
	_ram_z = -BELT_W / 2.0 - 0.12
	_ram.position = Vector3(INSPECT, BELT_Y + NUG / 2.0, _ram_z)
	add_child(_ram)
	box(Vector3(0.3, 0.2, 0.05), Vector3.ZERO, w.surface("hazard", Color(1, 1, 1)), _ram)
	box(Vector3(0.05, 0.05, 0.5), Vector3(0.0, 0.0, -0.27), steel, _ram)


## Pupitre incliné vers le joueur : vert à gauche, rouge à droite (sans effet au poste d'un autre).
func _desk(keep: Callable, burn: Callable, remote: bool) -> void:
	var desk := Node3D.new()
	desk.position = Vector3(0.05, 0.0, -0.92)
	desk.rotation.y = 0.015
	add_child(desk)
	box(Vector3(0.9, 0.88, 0.34), Vector3(0.0, 0.44, 0.0), w.surface("machine", BODY), desk)
	var plate := Node3D.new()
	plate.position = Vector3(0.0, 0.92, 0.0)
	plate.rotation.x = -0.4  # le dessus regarde le joueur
	desk.add_child(plate)
	box(Vector3(1.0, 0.06, 0.44), Vector3.ZERO, w.surface("steel", FRAME), plate)
	for k in 2:
		var x := 0.24 if k == 0 else -0.24
		box(Vector3(0.26, 0.04, 0.26), Vector3(x, 0.05, 0.0), w.material(Color(0.05, 0.05, 0.06)), plate)
		var b := box(Vector3(0.18, 0.06, 0.18), Vector3(x, 0.09, 0.0), w.material(GREEN if k == 0 else RED, true), plate)
		b.set_meta("out", Vector3.UP)
		if not remote:
			b.set_meta("press", "sort")
			b.set_meta("on_press", keep if k == 0 else burn)
			b.set_meta("hint", "HINT_SORT_KEEP" if k == 0 else "HINT_SORT_BURN")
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


## Pavé du poste (MineFloor.box), sous parent.
func box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = self) -> StaticBody3D:
	return w.box(parent, size, pos, mat)
