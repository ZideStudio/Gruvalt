class_name CollectorModel
extends RefCounted
## Habit du collecteur (Collector) : machine industrielle. Carcasse en panneaux rivetés (surface « machine », teinte du
## skin de la salle : CollectorSkins), socle étagé, montants carrés aux coins de la façade, capot ; gueule en retrait
## d'escalier (cadre, marche intérieure, dents d'aspiration en haut et en bas, parois qui foncent vers le fond noir) ;
## linteau barré de bandes « danger », ouïes, trois voyants sous la gueule (sous tension, vente, coupé), lampe de travail
## qui éclaire la façade (les lampes du plafond la prennent de biais : elle paraissait noire). Cotes avant la
## mise à l'échelle (Collector._piece) ; le conduit est à part (CollectorPipe).

const POST := 0.12  # section des montants
const BAR := 0.09  # cadre de la gueule
const STEP := 0.04  # marche intérieure de la gueule
const TEETH := 5  # dents en haut, autant en bas, décalées d'un demi-pas
const CAP := 0.08  # épaisseur du capot
const INNER := Color(0.07, 0.08, 0.085)  # parois de la gueule, de plus en plus sombres vers le fond
const LEDS := [Color(0.25, 1.0, 0.35), Color(1.0, 0.65, 0.1), Color(1.0, 0.15, 0.1)]  # sous tension, vente, coupé


static func build(c: Collector) -> void:
	var w := c.world
	var hull := CollectorSkins.hull(w)
	var trim := CollectorSkins.iron(w)
	var m: Vector2 = Collector.MOUTH
	var d := Collector.D
	var h := Collector.H
	var r := Collector.RECESS
	var lip := Collector.LIP
	var top := lip + m.y
	var mid := lip + m.y / 2
	var front := d - r / 2
	# Carcasse, pleine autour de la gueule.
	c._piece(Vector3(Collector.W, h, d - r), Vector3(0, h / 2, (d - r) / 2), hull)
	c._piece(Vector3(Collector.W, lip, r), Vector3(0, lip / 2, front), hull)
	c._piece(Vector3(Collector.W, h - top, r), Vector3(0, (h + top) / 2, front), hull)
	var side := (Collector.W - m.x) / 2
	for s in [-1, 1]:
		c._piece(Vector3(side, m.y, r), Vector3(s * (m.x + side) / 2, mid, front), hull)
	# Socle en deux marches, capot, montants des coins de la façade.
	var base := w.surface("iron", Color(0.11, 0.11, 0.12))
	c._piece(Vector3(Collector.W + 0.08, 0.1, d + 0.05), Vector3(0, 0.05, d / 2 + 0.005), base, false)
	c._piece(Vector3(Collector.W + 0.16, 0.05, d + 0.1), Vector3(0, 0.025, d / 2 + 0.01), base, false)
	c._piece(Vector3(Collector.W + 0.06, CAP, d + 0.04), Vector3(0, h + CAP / 2, d / 2), trim, false)
	for s in [-1, 1]:
		c._piece(Vector3(POST, h, POST), Vector3(s * (Collector.W / 2 - POST / 2 + 0.02), h / 2, d - POST / 2 + 0.02), trim, false)
	_mouth(c, trim, mid, top)
	# Linteau barré de bandes « danger », entre les montants.
	var band := Collector.W - 2 * POST - 0.04
	c._piece(Vector3(band, 0.12, 0.03), Vector3(0, top + BAR + 0.1, d + 0.015), CollectorSkins.hazard(w), false)
	# Ouïes sur le haut de la façade, à gauche.
	for k in 4:
		w.look.detail(c._piece(Vector3(0.46, 0.03, 0.02), Vector3(-0.42, top + 0.36 + k * 0.08, d + 0.01), trim, false), 2)
	_leds(c, lip)
	_lamp(c, trim)


## Lampe de travail au bout d'un bras du capot, penchée vers la façade ; éteinte avec le décor de la salle
## (RoomSkin.lamp). Pas dans une salle voisine : une lampe de plus à payer pour un décor vu de loin.
static func _lamp(c: Collector, trim: Material) -> void:
	var w := c.world
	var y := Collector.H + CAP / 2
	var z := Collector.D + 0.3
	c._piece(Vector3(0.06, 0.04, 0.34), Vector3(0, y, Collector.D + 0.15), trim, false)
	c._piece(Vector3(0.24, 0.08, 0.13), Vector3(0, y - 0.02, z), trim, false)
	if not w.rival.is_empty():
		return
	c._piece(Vector3(0.2, 0.02, 0.1), Vector3(0, y - 0.065, z), RoomSkin.glow(w, Color(1, 0.93, 0.78), 0.8), false)
	var l := SpotLight3D.new()
	l.light_color = Color(1, 0.94, 0.82)
	l.light_energy = 2.2
	l.spot_range = 3.2 * c._k
	l.spot_angle = 55.0
	l.position = Vector3(0, y - 0.08, z) * c._k
	l.rotation.x = -1.05  # vers le bas et la façade (-z)
	c.add_child(RoomSkin.lamp(w, l))


## Gueule : cadre en relief, marche intérieure, dents d'aspiration (jamais au fond, qui reste noir : Engulf n'y
## noircit les copies que là), parois qui foncent, fond noir sans lumière.
static func _mouth(c: Collector, trim: Material, mid: float, top: float) -> void:
	var w := c.world
	var m: Vector2 = Collector.MOUTH
	var d := Collector.D
	var r := Collector.RECESS
	var lip := Collector.LIP
	for s in [-1, 1]:
		c._piece(Vector3(m.x + 2 * BAR, BAR, 0.04), Vector3(0, mid + s * (m.y / 2 + BAR / 2), d + 0.02), trim, false)
		c._piece(Vector3(BAR, m.y, 0.04), Vector3(s * (m.x / 2 + BAR / 2), mid, d + 0.02), trim, false)
		c._piece(Vector3(m.x, STEP, 0.06), Vector3(0, mid + s * (m.y / 2 - STEP / 2), d - 0.03), trim, false)
		c._piece(Vector3(STEP, m.y - 2 * STEP, 0.06), Vector3(s * (m.x / 2 - STEP / 2), mid, d - 0.03), trim, false)
	var steel := w.surface("steel", CollectorSkins.teeth(w))
	var pitch := (m.x - 2 * STEP) / TEETH
	for k in TEETH:
		var x := -m.x / 2 + STEP + (k + 0.5) * pitch
		c._piece(Vector3(pitch * 0.55, 0.07, 0.1), Vector3(x + pitch / 4, top - STEP - 0.035, d - 0.09), steel, false)
		c._piece(Vector3(pitch * 0.55, 0.06, 0.1), Vector3(x - pitch / 4, lip + STEP + 0.03, d - 0.09), steel, false)
	var len := (r - 0.06) / 2
	for k in 2:  # parois : avant, puis fond plus sombre
		var mat := w.material(INNER.darkened(0.55 * k))
		var z := d - 0.06 - len / 2 - k * len
		for s in [-1, 1]:
			c._piece(Vector3(0.012, m.y, len), Vector3(s * (m.x / 2 - 0.006), mid, z), mat, false)
			c._piece(Vector3(m.x - 0.024, 0.012, len), Vector3(0, mid + s * (m.y / 2 - 0.006), z), mat, false)
	# Fond noir, sans lumière : on ne voit que la poussière aspirée.
	c._piece(Vector3(m.x, m.y, 0.02), Vector3(0, mid, d - r + 0.01), w.material(Color(0.01, 0.01, 0.012)), false)
	c._piece(Vector3(m.x, 0.02, r), Vector3(0, lip + 0.01, d - r / 2), w.material(Color(0.02, 0.02, 0.022)), false)


## Trois voyants carrés sur une plaque, sous la gueule ; leurs matériaux sont à lui (Collector.leds), pas au cache.
static func _leds(c: Collector, lip: float) -> void:
	var w := c.world
	var y := lip - BAR - 0.1
	c._piece(Vector3(0.36, 0.12, 0.02), Vector3(0, y, Collector.D + 0.01), w.material(Color(0.05, 0.05, 0.055)), false)
	c.leds.clear()
	for k in 3:
		var led := StandardMaterial3D.new()
		led.albedo_color = LEDS[k].darkened(0.75)
		led.emission = LEDS[k]
		led.emission_energy_multiplier = 1.6
		CelShading.toon(led)
		c.leds.append(led)
		c._piece(Vector3(0.07, 0.06, 0.02), Vector3((k - 1) * 0.11, y, Collector.D + 0.025), led, false)


## Poussière qui s'engouffre dans la gueule (graphismes hauts).
static func draft(c: Collector) -> CPUParticles3D:
	var draft := CPUParticles3D.new()
	draft.emitting = c.powered
	var dm := BoxMesh.new()
	dm.size = Vector3.ONE * 0.02
	draft.mesh = dm
	draft.material_override = c.world.material(Color(0.6, 0.6, 0.62))
	draft.amount = 30
	draft.lifetime = 0.7
	draft.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	draft.emission_box_extents = Vector3(Collector.MOUTH.x / 2 + 0.2, Collector.MOUTH.y / 2 + 0.15, 0.1) * c._k
	draft.direction = Vector3(0, 0, -1)
	draft.spread = 8
	draft.gravity = Vector3.ZERO
	draft.initial_velocity_min = 1.2
	draft.initial_velocity_max = 2.0
	draft.position = Vector3(0, Collector.LIP + Collector.MOUTH.y / 2, Collector.D + 0.7) * c._k
	c.add_child(draft)
	c.world.look.detail(draft, 2)
	return draft
