class_name SlotMachine
extends StaticBody3D
## Machine à sous (construction : SlotCabinet). Éteinte, vitre noire, tant qu'on ne l'a pas activée au terminal.
## Ensuite, seul le levier tiré à la main la lance, contre la mise ; quelques coups par période (balance.json,
## "slot"), après quoi elle surchauffe : tout s'éteint (elle fume) jusqu'à la fin de la période. Le tirage est
## fait d'avance (SlotOdds) ; les rouleaux s'arrêtent sur une face qui le montre. Le corps de la machine n'est
## que la collision de sa vitre ; les autres pièces sont des corps à part, sans interaction.

const RESULT_TIME := 4.0  # affichage du résultat
const FLASH_TIME := 2.5  # clignotement des ampoules après un gain (doublé pour un gros lot)
const BIG_WIN := 40.0  # multiplicateur d'un gros lot
const IDLE := Color(1.0, 0.82, 0.55)  # ampoules au repos
const CHASE := 0.22  # battement des ampoules qui courent au repos (s)

var world: MineFloor
var strips := []  # rouleau -> STOPS symboles, du haut vers le bas de sa bande
var reels: Array[MeshInstance3D] = []
var reel_mat: StandardMaterial3D
var bulbs: Array[StandardMaterial3D] = []
var bet_label: Label  # afficheur (SlotCabinet) : mise ou gain, suivis du billet
var bet_bill: Icon
var info_label: Label
var lamp: OmniLight3D
var smoke: CPUParticles3D
var lever: SlotLever
var spinning := false
var _line := []
var _bet := 0.0
var _gain := 0.0
var _combo := ""
var _result_left := 0.0
var _flash_left := 0.0
var _blink := 0.0
var _lights := ""  # état affiché des lumières : "off", "idle" ou "flash"
var _chase := 0  # au repos, une ampoule sur trois plus vive, qui avance d'un cran à chaque battement


func setup(w: MineFloor) -> void:
	world = w
	var rng := RandomNumberGenerator.new()
	rng.seed = 11  # bandes fixes, différentes d'un rouleau à l'autre
	var names := SlotOdds.symbols()
	for j in 3:
		var strip: Array = names + names.slice(0, SlotCabinet.STOPS - names.size())
		for k in range(strip.size() - 1, 0, -1):
			var r := rng.randi_range(0, k)
			var swap = strip[k]
			strip[k] = strip[r]
			strip[r] = swap
		strips.append(strip)
	SlotCabinet.build(self, w)
	for reel in reels:
		reel.rotation.x = w.rng.randi_range(0, SlotCabinet.STOPS - 1) * SlotCabinet.STEP
	if not w.rival.is_empty():  # salle voisine : allumée, figée
		set_process(false)
		_light(true, 0.0)


func activated() -> bool:
	return GameState.level("slot") > 0


func bet() -> float:
	return GameState.value("slot_bet")


func usable() -> bool:
	return activated() and not spinning and spins_left() > 0 and GameState.money >= bet()


## Aide du levier.
func lever_hint() -> String:
	if not activated():
		return tr("SLOT_OUT_OF_ORDER")
	if spinning:
		return ""
	if spins_left() == 0:
		return tr("OVERHEATED")
	if GameState.money < bet():
		return tr("NOT_ENOUGH_TO_BET") % int(bet())
	return tr("PULL_LEVER") % int(bet())


func spin() -> void:
	if not usable():
		return
	spinning = true
	_bet = bet()
	GameState.money -= _bet
	use_spin()
	_result_left = 0.0
	_line = SlotOdds.roll(world.rng)
	var time: float = Economy.data.slot.spin_time / GameState.value("slot_speed")
	for j in 3:
		var faces := []
		for k in SlotCabinet.STOPS:
			if strips[j][k] == _line[j]:
				faces.append(k)
		var reel := reels[j]
		var from := fposmod(reel.rotation.x, TAU)
		var stop: float = faces.pick_random() * SlotCabinet.STEP
		var goal := stop + TAU * ceilf((from - stop) / TAU + 2 + j)  # au moins 2 + j tours : arrêts en cascade
		reel.rotation.x = from
		var t := reel.create_tween()
		t.tween_property(reel, "rotation:x", goal + 0.12, time * (0.6 + 0.2 * j)).set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT)
		t.tween_property(reel, "rotation:x", goal, 0.15).set_trans(Tween.TRANS_SINE)  # léger rebond
		if j == 2:
			t.tween_callback(_stopped)


func _stopped() -> void:
	spinning = false
	for reel in reels:
		reel.rotation.x = fposmod(reel.rotation.x, TAU)
	var pay := SlotOdds.payout(_line)
	_gain = _bet * pay.mult
	GameState.money += _gain
	_combo = _combo_text(pay)
	GameState.journal.record("spin")
	if pay.mult >= BIG_WIN:
		GameState.journal.record("jackpot")
	_result_left = RESULT_TIME
	if pay.mult > 1.0:
		_flash_left = FLASH_TIME * (2.0 if pay.mult >= BIG_WIN else 1.0)
	GameState.save_game()


func _combo_text(pay: Dictionary) -> String:
	match pay.kind:
		"three":
			return "3× " + tr(Economy.data.slot.symbols[pay.symbol].name).to_upper()
		"bars":
			return tr("ANY_3_BARS")
		"cherries":
			return "%d× %s" % [pay.count, tr("CHERRY").to_upper()]
	return tr("NO_WIN")


func _process(delta: float) -> void:
	_result_left -= delta
	_flash_left -= delta
	# Allumée tant qu'il reste des coups, et jusqu'au bout du dernier (rouleaux puis résultat). Éteinte ou en
	# surchauffe : afficheur noir, vitre et ampoules éteintes.
	var on := activated() and (spins_left() > 0 or spinning or _result_left > 0.0)
	smoke.emitting = activated() and not on
	var big := ""
	var small := ""
	if on and _result_left > 0.0:
		big = "+" + UiKit.money(_gain) if _gain > 0.0 else tr("BET_AMOUNT") % int(bet())
		small = _combo
	elif on:
		big = tr("BET_AMOUNT") % int(bet())
	if bet_label.text != big:
		bet_label.text = big
		bet_bill.visible = not big.is_empty()
	if info_label.text != small:
		info_label.text = small
	_light(on, delta)


## Vitre et ampoules : noires éteinte, chaudes au repos, couleurs au hasard qui clignotent après un gain.
func _light(on: bool, delta: float) -> void:
	var state := "off" if not on else "flash" if _flash_left > 0.0 else "idle"
	if state == "flash":
		_blink -= delta
		if _blink > 0.0:
			return
		_blink = 0.09
		for b in bulbs:
			var c := Color.from_hsv(randf(), 0.85, 1.0)
			b.albedo_color = c
			b.emission = c
			b.emission_energy_multiplier = 2.5
		lamp.light_color = bulbs.pick_random().emission
		lamp.light_energy = 1.6
		lamp.visible = true
	elif state != _lights or state == "idle":
		if state == "idle":
			_blink -= delta
			if _blink > 0.0 and state == _lights:
				return
			_blink = CHASE
			_chase += 1
		for i in bulbs.size():
			var b := bulbs[i]
			b.albedo_color = IDLE if on else Color(0.15, 0.14, 0.13)
			b.emission = IDLE
			b.emission_energy_multiplier = (1.3 if (i + _chase) % 3 == 0 else 0.45) if on else 0.0
		lamp.light_color = IDLE
		lamp.light_energy = 0.25 if on else 0.0
		lamp.visible = on
	if state != _lights:
		reel_mat.albedo_color = Color.WHITE if on else Color(0.2, 0.2, 0.2)
		reel_mat.emission_energy_multiplier = 0.9 if on else 0.0
	_lights = state


## Coups de machine à sous restants avant la surchauffe. Une période commence au premier coup ; le temps
## réel compte, jeu fermé compris.
static func spins_left() -> int:
	var spins := int(GameState.value("slot_heat"))
	if Time.get_unix_time_from_system() >= float(GameState.slot.until):
		return spins
	return maxi(0, spins - int(GameState.slot.used))


## Secondes avant la fin de la période en cours (la surchauffe cesse alors).
static func cooldown() -> float:
	return maxf(0.0, float(GameState.slot.until) - Time.get_unix_time_from_system())


static func use_spin() -> void:
	var now := Time.get_unix_time_from_system()
	if now >= float(GameState.slot.until):
		GameState.slot = {"used": 0, "until": now + float(Economy.data.slot.period)}
	GameState.slot.used = int(GameState.slot.used) + 1
