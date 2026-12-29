class_name Elevator
extends Node3D
## Ascenseur physique : gaine en béton et cabine (construite par ElevatorCabin). Doubles portes (palière, fournie
## par l'étage, et vitrée de la cabine) qui bougent ensemble ; sans joueur dans la cabine, elles se referment
## après 5 s. On va gratuitement à tout étage déjà atteint, le suivant se débloque en payant. Montée et descente
## en douceur avec un léger rebond ; les étages traversés ne sont qu'une coque, chargée au passage. Au-delà de
## quelques étages, trajet express si l'amélioration est achetée (ElevatorExpress).
## La porte est capricieuse : une fois sur dix, elle reste bloquée à l'arrivée (elle s'entrouvre et se
## referme, lumière orange) ; le bouton « ouvrir » réussit alors 99 fois sur 100. Pendant un boss, elle est hors
## tension (set_powered) : noire, sourde aux boutons, porte palière éteinte.
## Objectif (prix de l'étage suivant, écrans : ElevatorCabin) : caché sur un nouvel étage tant que la porte ne s'est
## pas refermée derrière le joueur, et sur un étage de boss tant que celui-ci n'est pas battu. Nouvelle partie : portes
## closes, boutons sans effet (locked) tant que le joueur n'a pas appris à bouger (Tutorial). Au-dessus du dernier étage, le 0 (Surface) : la
## porte y force, puis la cabine tombe au fond de la phase suivante (ElevatorCrash).

const SPACING := 18.5  # distance verticale entre deux étages (au-dessus de MineFloor.ROOF)
const SPEED := 1.0  # chemin de Shaft.trip parcouru par seconde, × l'amélioration elevator_speed
const START := 0.6  # vitesse au départ (× la moyenne) : la cabine démarre franchement, puis freine en douceur
const BOUNCE := 0.6  # durée du rebond à l'arrivée (s)
const SCALE := 1.25  # emprise de la cabine par rapport à l'humain de référence
const HALF := Vector3(1.15 * SCALE, 3.0, 1.0 * SCALE)  # demi-largeur, hauteur intérieure, demi-profondeur
const DOOR_W := 1.4 * SCALE  # ouverture de la cabine
const LANDING_W := 1.6 * SCALE  # ouverture de la porte palière
const DOOR_H := 2.5
const CABIN_Z := -0.55 - HALF.z  # centre de la cabine ; le mur de l'étage occupe z ∈ [-0.5, 0]
const SHAFT_X := HALF.x + 0.075  # demi-largeur intérieure de la gaine
const CLOSE_DELAY := 5.0
const BELL := 3.0  # du carillon d'arrivée (ElevatorSound.EARLY avant l'arrêt) à l'ouverture des portes (s)
const ARRIVAL_OPEN_CHANCE := 0.9
const BUTTON_OPEN_CHANCE := 0.99
const HINTS := {"call": "CALL_ELEVATOR", "open": "OPEN_DOORS", "close": "CLOSE_DOORS", "alarm": "EMERGENCY_CALL"}

var world: MineFloor
var shaft: Node3D  # murs de la gaine, refaits quand la phase change (sa hauteur avec)
var cabin := Node3D.new()
var lamp := OmniLight3D.new()
var spill_in := OmniLight3D.new()  # lumière de la salle qui entre par la porte (CabinLight)
var spill_out := OmniLight3D.new()  # celle du plafonnier qui en sort
var flicker := CabinFlicker.new()  # plafonnier sur le fusible grillé
var fuses: FuseBox  # tableau électrique (CabinPower : ce qu'il change à la cabine)
var purge: CabinPurge  # avale les pépites de la cabine avant chaque trajet
var sound: ElevatorSound  # musique d'attente, carillon, portes
var fixture_mat := StandardMaterial3D.new()  # plafonnier, qui s'allume comme la lampe
var glass := []  # panneaux vitrés (meta closed_x / open_x)
var outer := []  # battants de la porte palière de l'étage courant
var screen_floor := Label3D.new()
var screen_entry := Label3D.new()
var screen_level := Label3D.new()
var arrow := LiftArrow.new()  # à gauche du numéro, pendant les trajets
var screen_price := ScreenUI.new()  # objectif : petit écran 2D plutôt qu'un Label3D, pour le billet (ElevatorCabin)
var price_label := Label.new()
var missions_label := Label.new()  # missions de l'étage finies, sous le prix
var _missions := Vector2i.ZERO
var is_open := false
var riding := false  # de la saisie validée jusqu'à l'arrivée
var ride_target := 0  # étage visé par le dernier trajet (vue d'un joueur : brouillée vers le 0)
var moving := false
var light_on := true
var powered := true  # hors tension pendant un boss
var glow := 0.0  # lampe de la cabine hors tension (épreuve « remplissez l'ascenseur »)
var decor: Array = []  # ce qui luit dans le décor du skin de la cabine (CabinSkin) : éteint avec sa lampe
var decor_lit := true
var held_open := false  # portes tenues ouvertes, même hors tension (épreuve « remplis l'ascenseur »)
var locked := false  # nouvelle partie (Tutorial) : boutons sans effet tant que le joueur n'a pas appris à bouger
var entry := ""
var _keys := ""  # touches tapées depuis le dernier OK, sans la limite de l'affichage (code de AdminConsole)
var _message := ""
var _message_time := 0.0
var _close_timer := 0.0
var _reroll := false  # skin aléatoire (Cosmetics) : nouveau tirage à la prochaine fermeture sans le joueur
var _orange := 0.0  # clignotement orange restant (s), lors d'une panne de porte
var _red := 0.0  # clignotement rouge restant (s) : alarme du 0, chute
var _warn := 0.0  # clignotement rouge et orange restant (s) : porte qui force au 0
var _from_y := 0.0
var _target_y := 0.0
var _ride_t := 0.0
var _duration := 0.0
var express: ElevatorExpress  # trajet express en cours, sinon null
var _passing: Array[int] = []  # étages traversés sans arrêt
var _shells := {}  # étage traversé -> sa coque, tant que la cabine est proche
var _shown_floor := 0


func setup(w: MineFloor) -> void:
	world = w
	build_shaft()
	add_child(cabin)
	ElevatorCabin.build(self, w)
	purge = CabinPurge.new(self, w)
	sound = ElevatorSound.new(self)
	cabin.add_child(sound)


## Murs de la gaine, d'un étage sous le premier (la montée d'une nouvelle partie) jusqu'au sol du 0.
func build_shaft() -> void:
	if shaft:
		shaft.free()
	shaft = Node3D.new()
	add_child(shaft)
	if fuses:
		fuses.rebuild()  # partie chargée, nouvelle phase : le tableau d'après la partie
	var w := world
	var top := Shaft.floor_y(int(Economy.data.last_floor) + 1)
	var concrete := w.surface("wall", Color(0.28, 0.27, 0.26))
	var back := CABIN_Z - HALF.z - 0.05  # face intérieure du fond de la gaine
	var low := Shaft.gap(int(Economy.data.floor_min)) + 1.0
	for s in [-1, 1]:
		w.box(shaft, Vector3(0.25, top + low, -0.5 - back), Vector3(s * (SHAFT_X + 0.125), (top - low) / 2, (back - 0.5) / 2), concrete)
	w.box(shaft, Vector3(SHAFT_X * 2 + 0.5, top + low, 0.25), Vector3(0, (top - low) / 2, back - 0.125), concrete)


## Alarme : la lumière clignote en rouge pendant sec secondes (0 : l'arrête).
func alarm(sec: float) -> void:
	_red = sec


## Panne qui s'annonce : rouge et orange en alternance pendant sec (0 : arrêt) ; l'alarme (rouge) passe devant.
func warn(sec: float) -> void:
	_warn = sec


func warning() -> bool:
	return _warn > 0.0


## Place la cabine, portes fermées, à l'étage de hauteur y.
func place(y: float, doors: Array) -> void:
	cabin.position = Vector3(0, y, CABIN_Z)
	outer = doors
	for g in glass:
		g.position.x = g.get_meta("closed_x")
	is_open = false
	riding = false
	moving = false
	entry = ""
	_keys = ""
	_shown_floor = Shaft.floor_at(y)
	_lamp(0.0)
	screen_level.text = str(_shown_floor)


## Arrivée dans la partie : le joueur est dans la cabine, les portes s'ouvrent.
func intro() -> void:
	get_tree().create_timer(1.0, false).timeout.connect(_open_intro)  # en temps de jeu : après le chargement


## Sauf départ entre-temps : le minuteur d'un chargement précédent peut aussi tomber pendant un trajet.
func _open_intro() -> void:
	if not riding and not is_open:
		_set_doors(1.0)


## Porte refermée, joueur dehors : l'objectif de l'étage se dévoile ; après un trajet, le skin aléatoire se retire sans
## être vu changer.
func _closed_behind() -> void:
	if _reroll and not is_open and not _player_near():
		_reroll = false
		if Cosmetics.reroll(["elevator"]):
			CabinSkin.refresh(self)
	if not is_open and not GameState.objective_seen and not _player_near():
		GameState.objective_seen = true
		GameState.save_game()


## Portes à amount (0 fermées, 1 ouvertes).
func _set_doors(amount: float, duration := 0.6) -> Tween:
	if amount > 0.5 and not is_open:
		sound.opened()
	is_open = amount > 0.5
	_close_timer = CLOSE_DELAY
	var t := create_tween().set_parallel()
	for d in glass + outer:
		if is_instance_valid(d):
			t.tween_property(d, "position:x", lerpf(d.get_meta("closed_x"), d.get_meta("open_x"), amount), duration)
	return t


## Ouvre les portes, sauf panne : elles s'entrouvrent, se referment aussitôt, et la lumière clignote en orange.
func _try_open(chance: float) -> void:
	if randf() < chance:
		_set_doors(1.0)
		return
	_orange = 0.8
	sound.stuck()
	await _set_doors(0.15, 0.15).finished
	_set_doors(0.0, 0.12)


func _say(text: String, duration := 2.0) -> void:
	_message = text
	_message_time = duration


## Portes ouvertes et tenues ouvertes (on), ou rendues à la fermeture automatique.
func hold(on: bool) -> void:
	held_open = on
	if on and not is_open:
		_set_doors(1.0)


## Mise hors tension (boss) : portes fermées, cabine noire, boutons sans effet, bouton d'appel éteint (button :
## faux quand l'étage est en train de disparaître).
func set_powered(on: bool, button := true) -> void:
	powered = on
	if not on and is_open:
		_set_doors(0.0).finished.connect(_closed_behind)
	entry = ""
	_keys = ""
	for l in [screen_floor, screen_entry, screen_level, screen_price]:
		l.visible = on
	if button:
		world.light_call_button(on)


func _player_inside() -> bool:
	var p := world.player.global_position
	return absf(p.x) < HALF.x - 0.05 and absf(p.z - CABIN_Z) < HALF.z - 0.05 and absf(p.y - cabin.position.y) < 2.0


## Porte vitrée fermée, même en partie (FillTrial la ferme seule).
func glass_shut() -> bool:
	if glass.is_empty():
		return false
	var g: Node3D = glass[0]
	return absf(g.position.x - float(g.get_meta("open_x"))) > 0.05


## Point dans la cabine, en deçà de sa porte vitrée.
func in_cabin(p: Vector3) -> bool:
	var q := cabin.to_local(p)
	return absf(q.x) < HALF.x and q.z < HALF.z - ElevatorCabin.WALL / 2 and q.y > -0.2 and q.y < HALF.y


## Joueur dans la cabine ou sur le seuil.
func _player_near() -> bool:
	var p := world.player.global_position
	return absf(p.x) < SHAFT_X and p.z > CABIN_Z - HALF.z and p.z < 0.6 and absf(p.y - cabin.position.y) < 2.0


func press(k: String) -> void:
	if not powered or locked:
		world.sfx.ui("error", -6.0)  # bouton sans effet, hors tension
		return
	match k:
		"alarm":
			light_on = not light_on
			return
		"call":
			if not is_open and not riding:
				_set_doors(1.0)
			return
		"open":
			if not is_open and not riding:
				_try_open(BUTTON_OPEN_CHANCE)
			return
		"close":
			if is_open and not riding:
				_set_doors(0.0)
			return
	if riding:
		return
	if k != "OK":
		entry = (entry + k).right(3)
		_keys = (_keys + k).right(8)
		return
	var typed := entry
	entry = ""
	if AdminConsole.unlock(_keys):  # code de la console : l'étage affiché (ses 3 derniers chiffres) n'y compte pas
		_keys = ""
		world.sfx.ui("upgrade", -6.0)
		return
	_keys = ""
	if typed.is_empty():
		return
	var target := typed.to_int()
	if not CabinPower.may_ride(self, target):
		return
	var top: int = GameState.max_floor
	if target == GameState.floor_num:
		if not is_open:
			_try_open(BUTTON_OPEN_CHANCE)
	elif target >= int(Economy.data.floor_min) and target <= top:
		_ride(target, 0.0)
	elif target == top + 1:
		var price := GameState.unlock_price(top)
		if Economy.is_boss(top) and not GameState.boss_beaten(top):
			_refuse("BOSS_FIRST", target)
		elif GameState.money < price:
			_refuse("INSUFFICIENT_FUNDS", target, price)
		elif Economy.is_last_floor(top) and not Economy.playable(GameState.phase + 1) and not Economy.data.get("reset", false):
			_say(tr("DEMO_END"), 6.0)  # la dernière phase (reset) boucle sur elle-même : prestige
		else:
			_ride(target, price)
	else:
		_refuse("ACCESS_DENIED", target)


## Trajet refusé : why, clé du message affiché.
func _refuse(why: String, target: int, price := 0.0) -> void:
	_say(tr(why))
	world.sfx.ui("error", -6.0)
	Telemetry.note("refused", {"why": why, "to": target, "price": price, "money": GameState.money})


## Console : trajet jusqu'à target, sans payer (même un étage pas encore atteint).
func go(target: int) -> void:
	_ride(target, 0.0)


func _ride(target: int, price: float) -> void:
	riding = true
	ride_target = target
	if Economy.is_surface(target):  # paysage du 0 : fini plus vite, pendant la fermeture, la purge et la montée
		SurfacePrep.start(world, SurfacePrep.HURRY)
	_say(tr("GOING_UP") if target > GameState.floor_num else tr("GOING_DOWN"), 999.0)
	await _set_doors(0.0).finished
	if not _player_inside():
		riding = false
		_say(tr("CANCELLED"))
		return
	await purge.run()
	GameState.money -= price
	Telemetry.note("ride", {"from": GameState.floor_num, "to": target, "price": price, "left": GameState.money})
	if target > GameState.max_floor and not GameState.boss_fails.has(str(target)):  # pas un boss raté qu'on retente
		NetClimb.announce(WireClimb.Step.SURFACE if target == 0 else WireClimb.Step.FLOOR, target)
	_passing.clear()
	for f in range(mini(GameState.floor_num, target) + 1, maxi(GameState.floor_num, target)):
		_passing.append(f)
	_from_y = cabin.position.y
	world.prepare_floor(target)
	_target_y = world.level.position.y
	express = ElevatorExpress.start(self, GameState.floor_num, target)
	_duration = ElevatorExpress.time(GameState.floor_num, target)
	_ride_t = 0.0
	moving = true
	sound.ride()


## sure : la porte s'ouvre à coup sûr (après la chute).
func _arrive(sure := false) -> void:
	moving = false
	sure = sure or express != null  # après le choc d'un express, la porte s'ouvre à coup sûr
	express = null
	for shell in _shells.values():
		shell.free()
	_shells.clear()
	world.finish_ride()
	_reroll = true
	_message_time = 0.0
	riding = false
	if world.outdoors:  # le 0 : la porte force, puis la chute
		world.outdoors.arrived()
		return
	var chance := 1.0 if sure else ARRIVAL_OPEN_CHANCE
	get_tree().create_timer(BELL - ElevatorSound.EARLY, false).timeout.connect(_open_after_bell.bind(chance))


## Après le carillon ; un bouton a pu ouvrir entre-temps, ou un départ garder la porte fermée.
func _open_after_bell(chance: float) -> void:
	if not riding and not is_open:
		_try_open(chance)


## Étages traversés : leur coque n'existe que tant que la cabine en est proche.
func _stream_shells() -> void:
	for f in _passing:
		var y := Shaft.floor_y(f)  # la coque va jusqu'au haut de son étage de maintenance, plus haut au-dessus d'un boss
		var near := cabin.position.y > y - SPACING * 1.3 and cabin.position.y < y + Shaft.gap(f) + SPACING * 0.3
		if near and not _shells.has(f):
			_shells[f] = world.build_shell(f)
		elif not near and _shells.has(f):
			_shells[f].free()
			_shells.erase(f)


func _physics_process(delta: float) -> void:
	if moving:
		# Accélération et freinage en cosinus, puis un rebond amorti ; le joueur, libre de bouger, est transporté.
		_ride_t += delta
		var y := _target_y
		if _ride_t < _duration:
			var k := maxf(_ride_t, 0.0) / _duration  # courbe d'Hermite : pente START au départ, nulle à l'arrivée
			if express:
				y = lerpf(_from_y, _target_y, ElevatorExpress.ease(k))
			else:
				y = lerpf(_from_y, _target_y, START * k + (3.0 - 2.0 * START) * k * k - (2.0 - START) * k * k * k)
		elif express and not express.hit:
			express.impact()
		elif _ride_t < _duration + BOUNCE:
			var bt := (_ride_t - _duration) / BOUNCE
			y += signf(_target_y - _from_y) * 0.05 * sin(TAU * bt) * (1.0 - bt)
		var carried := _player_inside()
		var dy := y - cabin.position.y
		cabin.position.y = y
		if carried and express and _ride_t < _duration:
			express.carry(dy, _ride_t / _duration)
		elif carried:
			world.player.global_position.y += dy
		_stream_shells()
		sound.tick(_duration + BOUNCE - _ride_t)
		if _ride_t >= _duration + BOUNCE:
			_arrive()
		return
	if is_open and not riding and not held_open:
		if _player_near():
			_close_timer = CLOSE_DELAY
		else:
			_close_timer -= delta
			if _close_timer <= 0.0:
				_set_doors(0.0).finished.connect(_closed_behind)


func _process(delta: float) -> void:
	_message_time -= delta
	_lamp(delta)
	ElevatorCabin.screens(self)


## Plafonnier (couleur de la phase, clignotements d'alarme), lampes du seuil, décor lumineux. Aussi à la pose de la
## cabine (place) : le jeu démarre en pause, sous le menu, et la cabine doit déjà avoir sa lumière.
func _lamp(delta: float) -> void:
	var energy := CabinPower.energy(self, delta)
	lamp.light_color = CabinLight.tone()
	if _orange > 0.0:
		_orange -= delta
		lamp.light_color = Color(1, 0.5, 0.1)
		energy = 0.9 * float(int(_orange * 14) % 2)
	if _warn > 0.0:
		_warn -= delta
		lamp.light_color = Color(1, 0.08, 0.05) if int(_warn * 3.0) % 2 == 0 else Color(1, 0.5, 0.1)
		energy = 1.0
	if _red > 0.0:
		_red -= delta
		lamp.light_color = Color(1, 0.08, 0.05)
		energy = 1.1 * float(int(_red * 5) % 2)
	lamp.light_energy = energy if powered and (light_on or _orange > 0.0 or _red > 0.0 or _warn > 0.0) else glow
	fixture_mat.albedo_color = lamp.light_color.darkened(0.5)
	fixture_mat.emission = lamp.light_color
	fixture_mat.emission_energy_multiplier = lamp.light_energy * 2.5
	CabinLight.update(self)
	if decor_lit != (powered and light_on):
		decor_lit = powered and light_on
		for m in decor:
			m.emission_enabled = decor_lit
