class_name SlotMachine
extends StaticBody3D
## Machine à sous (caisse : SlotCabinet ; rouleaux et vitre : SlotReels ; lumières : SlotShow). Éteinte tant qu'on ne l'a
## pas activée au terminal. Ensuite, seul le levier tiré à la main la lance, contre la mise ; quelques coups par période
## (balance.json, "slot"). À l'arrêt du dernier, elle surchauffe aussitôt, jusqu'à la fin de la période : elle fume, tout
## s'éteint, sauf l'afficheur et son compte à rebours. Le tirage est fait d'avance (SlotOdds) ; les rouleaux s'arrêtent sur
## une face qui le montre. Le corps de la machine n'est que la collision de sa vitre ; les autres pièces sont des corps à
## part, sans interaction.

enum State { OFF, IDLE, SPIN, HOT }

const RESULT_TIME := 4.0  # affichage du gain, une fois compté
const BET_SIZE := 36  # taille de la mise ; celle du gain, seul à l'afficheur
const GAIN_SIZE := 50
const GAIN := Color(1.0, 0.82, 0.35)  # gain affiché
const SMOKE := Color(0.55, 0.55, 0.56)
const MOTOR := -22.0  # volume du ronronnement (dB)

var world: MineFloor
var state := State.OFF
var strips := []  # rouleau -> STOPS symboles, du haut vers le bas de sa bande
var forced := []  # ligne imposée au prochain coup (console)
var lights: SlotShow
var lever: SlotLever
# Pièces animées, remplies par SlotCabinet et SlotReels.
var reels: Array[MeshInstance3D] = []
var reel_mat: ShaderMaterial  # SlotReels.CRISP
var sheet_mat: ShaderMaterial  # table des gains
var bulbs: Array[StandardMaterial3D] = []
var neon: StandardMaterial3D
var lamp: OmniLight3D
var smoke: CPUParticles3D
var bet_label: Label  # afficheur : mise ou gain, suivis du billet ; compte à rebours de la surchauffe
var bet_bill: Icon
var info_label: Label  # « en surchauffe », dessous
var _line := []
var _bet := 0.0
var _gain := 0.0
var _climbing := false  # le montant du gain grimpe encore
var _result_left := 0.0
var _faces := [0, 0, 0]  # face de chaque rouleau devant la ligne de gain
var _motor: AudioStreamPlayer3D  # ronronnement, le temps du tirage


func setup(w: MineFloor) -> void:
	world = w
	var rng := RandomNumberGenerator.new()
	rng.seed = 11  # bandes fixes, différentes d'un rouleau à l'autre
	var names := SlotOdds.symbols()
	for j in 3:
		var strip: Array = names + names.slice(0, SlotReels.STOPS - names.size())
		for k in range(strip.size() - 1, 0, -1):
			var r := rng.randi_range(0, k)
			var swap = strip[k]
			strip[k] = strip[r]
			strip[r] = swap
		strips.append(strip)
	SlotCabinet.build(self, w)
	for reel in reels:
		reel.rotation.x = w.rng.randi_range(0, SlotReels.STOPS - 1) * SlotReels.STEP
	lights = SlotShow.new(self)
	if not w.rival.is_empty():  # salle voisine : allumée, figée
		set_process(false)
		lights.snap(true)
		return
	state = _rest()
	smoke.emitting = state == State.HOT
	lights.snap(state == State.IDLE)


func activated() -> bool:
	return GameState.level("slot") > 0


func bet() -> float:
	return GameState.value("slot_bet")


func usable() -> bool:
	return activated() and state != State.SPIN and spins_left() > 0 and GameState.money >= bet()


## Aide du levier.
func lever_hint() -> String:
	if not activated():
		return tr("SLOT_OUT_OF_ORDER")
	if state == State.SPIN:
		return ""
	if spins_left() == 0:
		return tr("OVERHEATED")
	if GameState.money < bet():
		return tr("NOT_ENOUGH_TO_BET") % int(bet())
	return tr("PULL_LEVER") % int(bet())


## Lance les rouleaux ; faux si la machine ne peut pas jouer.
func spin() -> bool:
	if not usable():
		return false
	lights.stop()  # un gain encore fêté : place au coup suivant
	_enter(State.SPIN)
	_bet = bet()
	GameState.money -= _bet
	use_spin()
	_result_left = 0.0
	_climbing = false
	_line = SlotOdds.roll(world.rng) if forced.is_empty() else forced
	forced = []
	_sound("coin", -11.0)
	_motor = world.sfx.loop("synth_slot_motor", to_global(SlotCabinet.AXIS), MOTOR)
	var time: float = Economy.data.slot.spin_time / GameState.value("slot_speed")
	for j in 3:
		var faces := []
		for k in SlotReels.STOPS:
			if strips[j][k] == _line[j]:
				faces.append(k)
		var reel := reels[j]
		var from := fposmod(reel.rotation.x, TAU)
		var stop: float = faces.pick_random() * SlotReels.STEP
		var goal := stop + TAU * ceilf((from - stop) / TAU + 2 + j)  # au moins 2 + j tours : arrêts en cascade
		reel.rotation.x = from
		_faces[j] = _face(reel)
		var t := reel.create_tween()
		t.tween_property(reel, "rotation:x", goal + 0.12, time * (0.6 + 0.2 * j)).set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT)
		t.tween_callback(_brake.bind(j))
		t.tween_property(reel, "rotation:x", goal, 0.15).set_trans(Tween.TRANS_SINE)  # léger rebond
		if j == 2:
			t.tween_callback(_stopped)
	return true


## Levier bloqué : la machine le fait savoir tout de suite.
func jam() -> void:
	world.sfx.at("synth_slot_jam", lever.global_position, -8.0, 0.05)
	if state == State.HOT:
		world.dust(lever.global_position, SMOKE)


## Le rouleau j s'arrête : son frein claque, le ronronnement baisse d'un cran et s'éteint avec le dernier.
func _brake(j: int) -> void:
	_sound("stop_%d" % (j + 1), -13.0)
	if j == 2:
		world.sfx.stop_loop(_motor, 0.6)
	elif is_instance_valid(_motor):
		_motor.create_tween().tween_property(_motor, "volume_db", MOTOR - 3.0 * (j + 1), 0.25)


func _stopped() -> void:
	for reel in reels:
		reel.rotation.x = fposmod(reel.rotation.x, TAU)
	var mult := SlotOdds.payout(_line)
	var tier := SlotOdds.tier(mult)
	_gain = _bet * mult
	GameState.money += _gain  # versé tout de suite : partir pendant la fête ne fait rien perdre
	GameState.journal.record("spin")
	if tier == SlotOdds.Tier.JACKPOT:
		GameState.journal.record("jackpot")
	_result_left = SlotShow.climb(tier) + RESULT_TIME
	_enter(_rest())  # c'était le dernier coup : la surchauffe se voit et s'entend avec le résultat, pas après
	if tier != SlotOdds.Tier.NONE:
		lights.play(tier)
		_climbing = true
	_texts()
	GameState.save_game()


func _process(delta: float) -> void:
	_result_left -= delta
	if state == State.SPIN:
		_ticks()
	else:
		_enter(_rest())
	lights.advance(delta, state == State.IDLE or state == State.SPIN, state == State.SPIN)
	_texts()  # après : le montant suit leur horloge


## Étage quitté (la cabine s'en va, il se fige) ou défait : ni ronronnement, ni lumières de fête derrière soi.
func _notification(what: int) -> void:
	if (what == NOTIFICATION_DISABLED or what == NOTIFICATION_EXIT_TREE) and lights != null:
		lights.stop()
		world.sfx.stop_loop(_motor)


## État de la machine, rouleaux arrêtés.
func _rest() -> State:
	return State.OFF if not activated() else State.HOT if spins_left() == 0 else State.IDLE


## Passe à l'état to, avec ce qui n'arrive qu'une fois : bruit et fumée de la surchauffe, bruit du rallumage.
func _enter(to: State) -> void:
	if to == state:
		return
	if to == State.HOT:
		_sound("hot", -10.0)
	elif to == State.IDLE and state != State.SPIN:
		_sound("ready", -16.0)
	state = to
	smoke.emitting = to == State.HOT


func _sound(id: String, db: float) -> void:
	world.sfx.at("synth_slot_" + id, to_global(SlotCabinet.AXIS), db)


func _face(reel: Node3D) -> int:
	return roundi(reel.rotation.x / SlotReels.STEP)


## Un cran par symbole qui passe la ligne de gain : le bruit ralentit avec les rouleaux.
func _ticks() -> void:
	for j in 3:
		var k := _face(reels[j])
		if k != _faces[j]:
			_faces[j] = k
			world.sfx.at("synth_slot_tick", reels[j].global_position, -12.0, 0.08)


## Afficheur : la mise ; après un coup gagnant, le montant seul, qui grimpe avec la sonnerie ; en surchauffe, le temps qu'il
## reste (le gain du dernier coup d'abord), « en surchauffe » dessous dès l'arrêt des rouleaux.
func _texts() -> void:
	var hot := state == State.HOT
	var win := _result_left > 0.0 and state != State.SPIN and _gain > 0.0
	var big := ""
	if win:
		big = "+" + UiKit.money(_gain * lights.rise())
	elif hot:
		var left := ceili(cooldown())
		big = "%d:%02d" % [floori(left / 60.0), left % 60]
	elif state != State.OFF:
		big = tr("BET_AMOUNT") % int(bet())
	if info_label.visible != hot:
		info_label.visible = hot
		info_label.text = tr("OVERHEATED").to_upper()
	if bet_label.text != big:
		var px := UiKit.size(GAIN_SIZE if win and not hot else BET_SIZE)
		bet_label.text = big
		bet_label.add_theme_font_size_override("font_size", px)
		bet_label.add_theme_color_override("font_color", GAIN if win else SlotCabinet.RED)
		# Place du montant final, calé à droite : ses chiffres défilent sans faire bouger le billet.
		bet_label.custom_minimum_size.x = bet_label.get_theme_font("font").get_string_size("+" + UiKit.money(_gain), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x if win else 0.0
		bet_bill.visible = win or state == State.IDLE or state == State.SPIN
	if _climbing and lights.rise() == 1.0:
		_climbing = false
		_land()


## Le montant arrive au total, sur la dernière note : il bondit et s'éclaire.
func _land() -> void:
	var row: Control = bet_label.get_parent()
	row.pivot_offset = row.size / 2.0
	var t := row.create_tween().set_parallel()
	t.tween_property(row, "scale", Vector2.ONE, 0.5).from(Vector2.ONE * 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(bet_label, "modulate", Color.WHITE, 0.7).from(Color(3.0, 3.0, 3.0))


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
