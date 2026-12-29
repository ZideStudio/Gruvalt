class_name SlotShow
extends RefCounted
## Lumières de la machine à sous et, avec elles, de la salle : une seule horloge, donc tout bat ensemble, sonneries comprises
## (BEAT). Machine : ampoules qui courent, néons, lampe, signes de la mise, rouleaux et table des gains éclairés par derrière ;
## tout noir éteinte ou en surchauffe. Salle (RoomLights) : tamisée pendant le tirage, puis selon le gain (SlotOdds.tier) trois pulsations
## dorées, ou chaque bandeau, la grille, le balisage et les LED du grand écran d'une autre couleur à chaque temps. Pas
## d'effet de salle pendant une épreuve, un boss ou un étage encore éteint ; ce qui prend l'éclairage pendant un spectacle
## l'arrête (w.rig.show : RoomLights). Dans la salle, moins de trois changements par seconde et jamais de noir : au-delà, il
## y a un risque épileptique ; seules les ampoules, minuscules, vont plus vite.

const BEAT := 0.34  # s d'un temps, le même que dans tools/synth/sfx_slots.py
const BEATS := {SlotOdds.Tier.SMALL: 3, SlotOdds.Tier.BIG: 12, SlotOdds.Tier.JACKPOT: 24}  # durée de chaque spectacle
const JINGLE := {SlotOdds.Tier.SMALL: ["synth_slot_win", -11.0], SlotOdds.Tier.BIG: ["synth_slot_big", -10.0],
	SlotOdds.Tier.JACKPOT: ["synth_slot_jackpot", -8.0]}  # sa sonnerie, son volume (dB)
const CLIMB := {SlotOdds.Tier.SMALL: 3, SlotOdds.Tier.BIG: 11, SlotOdds.Tier.JACKPOT: 23}  # temps où le montant finit de grimper : les
	# dernières pièces d'un petit gain, l'accord final des autres, qu'on laisse sonner sur le total
const SWING := {SlotOdds.Tier.SMALL: Vector2(1.5, 0.85), SlotOdds.Tier.BIG: Vector2(2.0, 1.1),
	SlotOdds.Tier.JACKPOT: Vector2(2.6, 1.3)}  # intensité de la salle sur le temps, puis juste avant le suivant
const REELS := 0.45  # éclat des rouleaux, assez bas pour ne pas déborder en halo sur les symboles
const SHEET := 0.5  # et de la table des gains
const TURN := 0.382  # décalage des teintes à chaque temps : jamais deux voisines de suite
const WARM := Color(1.0, 0.82, 0.55)  # ampoules au repos
const GOLD := Color(1.0, 0.7, 0.2)
const OFF := Color(0.1, 0.1, 0.105)  # ampoule ou néon éteint
const CHASE := 0.22  # pas des ampoules qui courent : au repos (s)
const RUSH := 0.08  # et pendant le tirage
const FADE := 0.5  # extinction de la machine, par à-coups, ou rallumage (s)
const GLOOM := 0.55  # plafond de la salle pendant le tirage

var m: SlotMachine
var w: MineFloor
var tier := SlotOdds.Tier.NONE  # spectacle en cours
var _t := 0.0  # s depuis son début (ou, sans spectacle, depuis la fin du dernier)
var _step := -1  # pas des ampoules affiché
var _beat := -1  # temps affiché par les LED du grand écran
var _power := 0.0  # la machine : 0 éteinte, 1 allumée
var _gloom := 1.0  # intensité du plafond
var _lights: RoomLights  # éclairage de la salle, tant qu'on le tient
var _led := false  # LED du grand écran allumées par nous


func _init(machine: SlotMachine) -> void:
	m = machine
	w = m.world


## Machine déjà dans son état, sans fondu : à sa construction (salle voisine : elle y reste).
func snap(lit: bool) -> void:
	_power = 1.0 if lit else 0.0
	_step = 0
	_bulbs()
	_glow()


## Un gain : sa sonnerie, et les lumières qui vont avec.
func play(rank: SlotOdds.Tier) -> void:
	tier = rank
	_t = 0.0
	_step = -1
	_beat = -1
	w.sfx.at(JINGLE[rank][0], m.to_global(SlotCabinet.AXIS), JINGLE[rank][1])


## Durée du spectacle d'un gain (s).
static func length(rank: SlotOdds.Tier) -> float:
	return BEATS.get(rank, 0) * BEAT


## Durée de la montée du montant d'un gain (s).
static func climb(rank: SlotOdds.Tier) -> float:
	return CLIMB.get(rank, 0) * BEAT


## Part du gain à afficher : de 0 à 1 pendant la sonnerie, de plus en plus vite ; 1 sans spectacle, ou s'il est interrompu.
func rise() -> float:
	return 1.0 if tier == SlotOdds.Tier.NONE else pow(minf(_t / climb(tier), 1.0), 2.0)


## Interrompt tout, sonnerie comprise ; la salle retrouve ses lumières.
func stop() -> void:
	if tier != SlotOdds.Tier.NONE:
		w.sfx.cut(JINGLE[tier][0])
	_end()


func _end() -> void:
	tier = SlotOdds.Tier.NONE
	_t = 0.0
	_step = -1
	_release()


## lit : la machine est en marche ; spinning : ses rouleaux tournent.
func advance(delta: float, lit: bool, spinning: bool) -> void:
	_t += delta
	if tier != SlotOdds.Tier.NONE and _t >= length(tier):
		_end()
	var show := tier != SlotOdds.Tier.NONE
	var before := _power
	_power = move_toward(_power, 1.0 if lit or show else 0.0, delta / FADE)
	var pace := BEAT / (tier * 2) if show else RUSH if spinning else CHASE
	if int(_t / pace) != _step or _power != before:
		_step = int(_t / pace)
		_bulbs()
	_glow(spinning)
	if show:
		_party()
	else:
		_dim(GLOOM if spinning else 1.0, delta)


## Ampoules : une sur trois plus vive, qui court ; dorées une sur deux pour un petit gain, arc-en-ciel qui défile au-delà.
func _bulbs() -> void:
	for i in m.bulbs.size():
		var c := WARM
		var e := 1.4 if (i + _step) % 3 == 0 else 0.4
		if tier != SlotOdds.Tier.NONE:
			c = GOLD if tier == SlotOdds.Tier.SMALL else RoomLights.hue(i / 7.0 - _step * 0.13)
			e = 3.0 if (i + _step) % 2 == 0 else 0.8
		m.bulbs[i].albedo_color = OFF.lerp(c, _power)
		m.bulbs[i].emission = c
		m.bulbs[i].emission_energy_multiplier = e * _power


## Néons (rouges, d'une autre couleur à chaque temps d'un gros gain), pommeau et boutons de la mise, lampe qui éclaire la façade
## et le sol devant, rouleaux et table des gains.
func _glow(spinning := false) -> void:
	var c := SlotCabinet.RED
	var k := 1.0
	var glare := 0.35
	if tier != SlotOdds.Tier.NONE:
		k = lerpf(1.7, 0.9, _phase())
		glare = 1.2
		if tier != SlotOdds.Tier.SMALL:
			c = RoomLights.hue(int(_t / BEAT) * TURN)
	elif spinning:
		k = 1.1 + 0.25 * sin(TAU * _t / BEAT)
	elif _power < 1.0:
		k = randf_range(0.3, 1.0)  # ils grésillent en s'éteignant ou en se rallumant
	m.neon.albedo_color = OFF.lerp(c, _power)
	m.neon.emission = c
	m.neon.emission_energy_multiplier = 2.2 * k * _power
	m.lever.knob_mat.emission_energy_multiplier = 0.8 * _power
	m.signs.emission_energy_multiplier = 1.4 * _power
	m.lamp.visible = _power > 0.0
	m.lamp.light_color = c.lerp(GOLD if tier == SlotOdds.Tier.SMALL else WARM, 0.3)
	m.lamp.light_energy = glare * k * _power
	var shade := lerpf(0.2, 1.0, _power)
	m.reel_mat.set_shader_parameter("shade", shade)
	m.reel_mat.set_shader_parameter("glow", REELS * _power)
	m.sheet_mat.set_shader_parameter("glow", SHEET * _power)


## Place dans le temps en cours : 0 sur le temps, 1 juste avant le suivant.
func _phase() -> float:
	return fmod(_t, BEAT) / BEAT


## Plafond de la salle, en fondu vers l'intensité k ; rendu dès qu'il est revenu à la normale.
func _dim(k: float, delta: float) -> void:
	if _gloom == k or not _hold():
		return
	_gloom = move_toward(_gloom, k, delta * (1.0 if k < 1.0 else 2.0))
	_lights.dim(_gloom)
	if _gloom == 1.0:
		_release()


## La salle pendant un gain.
func _party() -> void:
	if not _hold():
		return
	var k := lerpf(SWING[tier].x, SWING[tier].y, _phase())
	var beat := int(_t / BEAT)
	if tier == SlotOdds.Tier.SMALL:
		_lights.ceiling(GOLD, k)
		_lights.marks(GOLD)
		return
	_lights.rainbow(beat * TURN, k)
	if beat != _beat and is_instance_valid(w.board) and not Economy.is_boss(w.level_floor):  # sur un boss, elles ont un sens
		_beat = beat
		_led = true
		w.board.led_pattern(RoomLights.hue(beat * TURN), RoomLights.hue(beat * TURN + 0.5), beat % 2 == 1)


## Prend l'éclairage de la salle, si rien d'autre ne s'en sert.
func _hold() -> bool:
	if _lights != null:
		return true
	if is_instance_valid(w.trials.current) or w.bonuses.running() or not w.rig.has("strip") \
			or w.level.get_children().any(func(c: Node) -> bool: return c is BossTrial or c is Arrival):
		return false
	_lights = RoomLights.new(w)
	w.rig.show = self
	return true


## Rend la salle comme on l'a trouvée.
func _release() -> void:
	_gloom = 1.0
	if _lights != null and w.rig.get("show") == self:  # sinon l'étage a changé : ce n'est plus notre salle
		w.rig.erase("show")
		_lights.reset()
		if _led and is_instance_valid(w.board):
			w.board.leds(false)
	_lights = null
	_led = false
