class_name Player
extends CharacterBody3D
## Joueur FPS : déplacement, coup de pioche, gants (porter à la main les pépites visées, puis les lancer), seau
## (Bucket), aspirateur (remplit l'inventaire), utilisation du terminal, du collecteur, des leviers et des boutons.
## Action principale (« hit », clic gauche par défaut) : frapper, expulser, ramasser au seau, cliquer un écran,
## enfoncer un bouton ; action secondaire (« alt », clic droit) : aspirer, vider le seau ; E : utiliser, ramasser.

const SPEED := 5.0
const JUMP := 4.5
const SHORT_HOP := 3.0  # gravité × en montée, saut relâché : hauteur selon l'appui, maximum inchangé
const FALL := 2.0  # gravité × en chute : retomber vite sans changer la hauteur
const REACH := 3.5
const SEND_BURST := 4  # tirs de l'aspirateur par image physique, au plus
const SENS := 0.0025
const THROW := 9.0
const SHAKE_FADE := 1.5  # amortissement par défaut du tremblement (par seconde)
const SHAKE_MAX := 2.0  # tremblement le plus fort accepté (1 : chute de l'ascenseur)
const MOVES := ["forward", "back", "left", "right"]  # touches de déplacement, dans l'ordre de STEPS
const STEPS := [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]  # leur direction (x : droite, y : arrière)
const PITCH_MIN := -1.5  # regard le plus bas (rad)
const TARGETS := 8  # calque des cibles de la pioche que rien ne heurte (pépites rouges du boss : on_hit)

enum Tool { NONE, PICKAXE, BUCKET, VACUUM, PANINI, SCREWDRIVER, FUSE }  # le réseau ne connaît que les cinq premiers (Wire)
const TOOL_IDS := {"pickaxe": Tool.PICKAXE, "bucket": Tool.BUCKET, "vacuum": Tool.VACUUM, "screwdriver": Tool.SCREWDRIVER}
const SLOTS := 7  # emplacements au plus (touches tool_1 à tool_7 ; le 7e : fusibles de la fin de la phase 2)


## Outil d'un emplacement (« panini_3 » : le panini, « fuse_good » : un fusible).
static func tool_of(id: String) -> Tool:
	if GameState.is_fuse(id):
		return Tool.FUSE
	return Tool.PANINI if GameState.is_snack(id) else TOOL_IDS[id]


## Identifiant de base d'un outil (le panini : « panini »).
static func id_of(t: Tool) -> String:
	if t == Tool.FUSE:
		return "fuse"
	return "panini" if t == Tool.PANINI else str(TOOL_IDS.find_key(t))


## Emplacements d'un même genre, entre lesquels slot choisit (paninis, fusibles).
static func many(id: String) -> bool:
	return GameState.is_snack(id) or GameState.is_fuse(id)

signal moved(kind: String)  ## saut ("jump") ou accroupissement ("crouch") : les événements les suivent

var world: MineFloor
var hud: Hud
var tool := Tool.NONE:
	set(v):
		tool = v
		if v != Tool.NONE:  # historique des outils choisis, le plus récent en tête (ToolThrow : celui d'avant)
			recent.erase(v)
			recent.push_front(v)
var recent: Array[Tool] = []
var held: Array[Fragment] = []  # pépites portées à la main (autant que la prise des gants)
var target: Object  # ce que vise le réticule, mis à jour à chaque frame physique
var grabbed: Object  # levier tenu (grab) jusqu'au relâchement (release) de la touche qui l'a saisi
var grab_key := ""  # cette touche : action principale ou E (PlayerUse)
var vac := VacuumGun.new()
var bucket := Bucket.new()
var locked := false
var slot := ""  # emplacement du panini en main (plusieurs : ils se valent, mais la barre allume le bon)
var yaw_half := -1.0  # >= 0 : la vue ne tourne que de ± yaw_half autour de yaw_center (assis aux toilettes)
var yaw_center := 0.0
var pitch_min := PITCH_MIN  # relevé par une action de besoin (NeedUse) : on ne voit pas ce qui se passe plus bas
var look := Callable()  # (d: Vector2) : prend la souris à la place de la vue (couché au lit : SleepSequence)
var menu_open := false  # menu d'Échap ouvert (PauseMenu) : le joueur ne bouge plus, le jeu continue
var motion := PlayerMovement.new()  # posture, glissade, élan en l'air
var shadow := PlayerShadow.new()
var cine := CineMode.new()  # mode cinématique (console : cine), mode dev seulement
var inverted := []  # contrôles mélangés (PressureTrial) : direction de chaque touche de MOVES ; vide : normaux. Pas la caméra
var flip := 0.0  # vue retournée (PressureTrial) : roulis ajouté à la caméra, PI : tête en bas (la souris suit l'image)
var grounded := false  # ni saut ni glissade (FreezeTrial) : on marche
var pace := 1.0  # vitesse de marche relative (FreezeTrial : ralentie)
var drag := 1.0  # même chose, imposée par un besoin (vessie pleine : NeedsEffects)
var cramp := 0.0  # crampe de faim en cours (Cramp, s) : ni action, ni E, ni changement d'outil
## Clic pris par une épreuve (AnomalyTrial) : l'action principale et E l'appellent, sans rien utiliser, frapper ni ramasser.
var pointer := Callable()
## Vol pris par une épreuve (FlightTrial) : drive(direction, montée, pas) rend la vitesse, à la place de la marche.
var drive := Callable()
var cooldown := 0.0
var _shots := 0  # tirs de l'aspirateur depuis l'appui : la cadence monte (send_gap)
var _send_t := 0.0  # temps depuis le premier tir de l'appui : la cadence monte (send_gap)
var _grab_hold := 0.0  # durée de E maintenu : les gants continuent de ramasser
var trauma := 0.0
var _fade := SHAKE_FADE  # amortissement du tremblement en cours (par seconde)
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var cam := Camera3D.new()
var pick := Pickaxe.new()
var auto := PickAuto.new()  # frappe continue de la pioche (amélioration)
var snacker := SnackUse.new()  # panini : modèle en main, le prendre, le manger
var driver := Screwdriver.new()  # tournevis de la fin de la phase 2 (Toolbox) : vis et fusibles du tableau (FuseBox)
var fuse_hand := FuseHand.new()  # fusible retiré du tableau (FuseBox), celui de l'emplacement slot
var thrower := ToolThrow.new()  # lancer l'outil en main (touche « throw »)
var deploy := ToolDeploy.new()  # main de la vue : porte les outils, les range et les sort (animation de déploiement)
var emotes := Emotes.new()  # signe, pioche levée, seau sur la tête, étoile au sol (roue : EmoteWheel)


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | Roombot.LAYER
	platform_floor_layers = 0xFFFFFFFF & ~Roombot.LAYER  # un Roombot le porte lui-même (RoombotRide) : pas d'élan en plus
	add_child(motion.col)
	cam.position.y = 1.6
	cam.near = 0.05
	cam.fov = 75
	add_child(cam)
	cam.add_child(deploy)
	deploy.add_child(pick)
	pick.build(world)
	deploy.add_child(vac)
	vac.build(self)
	deploy.add_child(bucket)
	bucket.build(self)
	snacker.build(self)
	deploy.add_child(driver)
	driver.build(world)
	deploy.add_child(fuse_hand)
	fuse_hand.build(self)
	deploy.setup(self)
	thrower.p = self
	add_child(thrower)
	add_child(snacker)
	shadow.setup(self)  # après les outils, dont elle reprend les gestes
	emotes.setup(self)
	add_child(emotes)  # le dernier : il voit les gestes avant les outils
	equip(Tool.PICKAXE)
	if tool == Tool.NONE:  # pioche pas sur soi (jetée avant de quitter) : aucun outil visible en main
		show_tools(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Skin porté changé (Cosmetics) : pioche, seau, aspirateur et Roombots rhabillés.
func reskin() -> void:
	pick.refresh()
	SkinPalettes.dress(world, bucket, "bucket")
	SkinPalettes.dress(world, vac, "vacuum")
	if is_instance_valid(world.roombots):
		world.roombots.reskin()
	deploy.reskin()


## Équipe l'outil, ou le range s'il est déjà en main ; seulement un outil qu'on a sur soi (GameState.carried).
func equip(t: Tool) -> void:
	if not t in unlocked_tools():
		return
	tool = Tool.NONE if tool == t else t
	show_tools(true)


## Mains vides (nouvelle partie : le joueur prend lui-même sa pioche).
func empty_hands() -> void:
	tool = Tool.NONE
	deploy.drop()
	show_tools(not locked)


## Molette (si activée dans les paramètres, souris capturée) : outil suivant vers le bas, précédent vers le haut,
## parmi ceux qu'on a sur soi et en boucle ; elle ne range jamais l'outil.
func _scroll(step: int) -> void:
	if not Settings.get_value("scroll_tools") or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var tools := unlocked_tools().filter(func(t): return t != Tool.PANINI and t != Tool.FUSE)  # un seul pas chacun
	for t in [Tool.PANINI, Tool.FUSE]:
		if unlocked_tools().has(t):
			tools.append(t)
	if tools.is_empty():
		return
	var i := tools.find(tool)
	tool = tools[posmod(i + step, tools.size())] if i >= 0 else (tools[0] if step > 0 else tools[-1])
	if tool == Tool.PANINI or tool == Tool.FUSE:
		slot = GameState.tool_slots().filter(func(id): return tool_of(id) == tool)[0]
	show_tools(true)


## Outils sur soi, dans l'ordre des emplacements (touches tool_1 à tool_6, réglé dans l'inventaire).
func unlocked_tools() -> Array:
	return GameState.tool_slots().map(tool_of)


## Touche d'emplacement : son outil, s'il en a un.
func equip_slot(i: int) -> void:
	var tools := unlocked_tools()
	if i < tools.size():
		var id: String = GameState.tool_slots()[i]
		if many(id):
			if tool == tools[i] and slot != id:  # un autre panini, un autre fusible : il reste en main
				slot = id
				return
			slot = id
		equip(tools[i])


## Touche d'emplacement pressée (tool_1 à tool_6), ou -1.
func _slot_key(e: InputEvent) -> int:
	for i in SLOTS:
		if e.is_action_pressed("tool_%d" % (i + 1)):
			return i
	return -1


## Action de l'emplacement de l'outil (pour l'aide), celle du premier s'il n'est pas sur soi.
func slot_action(t: Tool) -> String:
	return "tool_%d" % (maxi(unlocked_tools().find(t), 0) + 1)


## Outil en main et HUD visibles ou non (masqués en vue écran) ; l'outil choisi sort ou rentre de lui-même (ToolDeploy).
func show_tools(on: bool) -> void:
	if on and not deploy.on:  # retour d'une vue écran (terminal…) : l'outil ressort à son animation de déploiement
		deploy.k = 0.0
	deploy.on = on
	deploy.apply()
	hud.visible = on


func swing_cooldown() -> float:
	return Economy.data.swing_cooldown / GameState.value("swing") / world.bonuses.mult("frenzy")


## Attente après un tir de l'aspirateur parti t s après le premier de l'appui (lui part tout de suite) : la cadence
## monte de 1 / send_start à send d'un même facteur par seconde, elle double à intervalle régulier (une montée qu'on
## sent jusqu'au bout, même vers 40 tirs/s : jamais lente puis d'un coup rapide), en send_ramp[0] + send_ramp[1] s par
## doublement ; au niveau de base, 500, 410, 350, 310 ms.
func send_gap(t: float) -> float:
	var top := GameState.value("send")
	var low := minf(1.0 / float(Economy.data.send_start), top)
	var span: Array = Economy.data.send_ramp
	var ramp := float(span[0]) + float(span[1]) * log(top / low) / log(2.0)
	return 1.0 / (low * pow(top / low, clampf(t / ramp, 0.0, 1.0)))


## Tremblement : le plus fort l'emporte, sans cumul (casser pendant une chute ne l'amplifie pas). amount de 0 à 1,
## jusqu'à SHAKE_MAX pour un choc violent (bloc sur la tête) ; time : durée jusqu'à l'arrêt (s), par défaut il
## s'amortit de SHAKE_FADE par seconde.
func shake(amount: float, time := 0.0) -> void:
	if Settings.get_value("shake") and amount >= trauma:
		trauma = clampf(amount, 0.0, SHAKE_MAX)
		_fade = trauma / time if time > 0.0 else SHAKE_FADE


func _unhandled_input(e: InputEvent) -> void:
	if menu_open:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var d: Vector2 = e.screen_relative * SENS * float(Settings.get_value("sensitivity"))
		if Settings.get_value("invert_x"):
			d.x = -d.x
		if Settings.get_value("invert_y"):
			d.y = -d.y
		if cos(flip) < 0.0:  # tête en bas : l'image suit toujours la souris
			d = -d
		if look.is_valid():
			look.call(d)
		elif cine.on:
			cine.aim(d)  # rendue lissée, image par image
		else:
			rotate_y(-d.x)
			if yaw_half >= 0.0:
				rotation.y = yaw_center + clampf(angle_difference(yaw_center, rotation.y), -yaw_half, yaw_half)
			cam.rotation.x = clampf(cam.rotation.x - d.y, pitch_min, 1.5)
	elif is_instance_valid(grabbed) and e.is_action_released(grab_key):
		grabbed.release()
		grabbed = null
	elif locked or cramp > 0.0:
		return
	elif e.is_action_pressed("toggle_hud"):
		Settings.set_value("hud", not Settings.get_value("hud"))
	elif e.is_action_pressed("hit"):
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			auto.press(self)
			_use(true)
	elif e.is_action_pressed("grab"):
		_grab()
		get_viewport().set_input_as_handled()
	elif _slot_key(e) >= 0:
		equip_slot(_slot_key(e))
	elif e.is_action_pressed("alt") and tool == Tool.BUCKET and deploy.steady():
		bucket.scoop(true)  # maintenu : voir _physics_process
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll(1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)


func _ray(mask: int) -> Dictionary:
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * REACH, mask)
	var skip: Array[RID] = []
	for f in held:
		skip.append(f.get_rid())
	q.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(q)


## from_press : vrai pour un clic, faux pour le clic maintenu (qui ne frappe que les blocs).
func _use(from_press := false) -> void:
	if pointer.is_valid():
		if from_press:
			pointer.call()
		return
	# Pépite visée : l'action principale la ramasse aussi (pas avec l'aspirateur, qui expulse ; avec la pioche, seulement
	# la pépite touchée par le rayon, pas celle qu'aide à viser la détection, et jamais devant un bloc à portée : la
	# frappe passe au travers des pépites, PickAuto.block ; E la ramasse toujours).
	var nub: Fragment = target as Fragment if is_instance_valid(target) else null  # le bloc visé a pu être cassé
	if from_press and nub and not tool in [Tool.VACUUM, Tool.BUCKET] and (tool == Tool.NONE or not held.is_empty() \
			or (_ray(1 | Fragment.LAYER | Roombot.LAYER).get("collider") == nub \
				and not (tool == Tool.PICKAXE and PickAuto.block(self)))) and Gloves.collect(self, nub):
		return
	var hit := _ray(1 | TARGETS | Roombot.LAYER | ToolItem.LAYER)
	var c: Object = hit.get("collider")
	if PlayerUse.usable(c):  # bouton, poste, écran, levier : au clic seulement, comme E
		if from_press:
			PlayerUse.activate(self, c, "hit")
		return
	if not held.is_empty():
		if from_press:
			Gloves.throw(self)
		return
	if c == null and from_press and PlayerUse.activate(self, PlayerUse.far_screen(self), "hit"):  # grand écran, de loin
		return
	if not deploy.steady():  # outil en train de sortir ou de rentrer : il ne sert pas encore
		return
	if tool == Tool.PANINI:  # le panini se mange à l'action principale, se lance avec la touche de lancer
		if from_press:
			snacker.eat()
		return
	if tool == Tool.BUCKET:  # le seau ramasse à l'action secondaire, se vide à la principale
		if from_press:
			bucket.pour()
		return
	# Pioche : le bloc visé (ou ce qui se frappe), sinon un coup dans le vent (Pickaxe.attack).
	if tool == Tool.PICKAXE and cooldown <= 0.0 and pick.attack(hit, swing_cooldown()):
		cooldown = swing_cooldown()


## Ce que vise le réticule. Avec la détection des gants, une pépite proche du rayon (jusqu'au premier obstacle)
## compte comme visée ; sans elle, il faut viser la pépite elle-même. Elle ne sert qu'aux gants, jamais au seau.
func _aim() -> Object:
	var hit := _ray(1 | Fragment.LAYER | Roombot.LAYER | ToolItem.LAYER)
	var c: Object = hit.get("collider")
	var assist := GameState.value("grab_assist")
	if c is Fragment or c is ToolItem or assist <= 0.0 or tool == Tool.BUCKET or held.size() >= int(GameState.value("grab")):
		return c
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var limit: float = from.distance_to(hit.position) if c else REACH
	var best: Fragment = null
	var box := Vector3(assist, assist, maxf(limit - 0.2, 0.0) / 2.0)  # le long du rayon, assist autour
	for f in world.frags.in_box(from + fwd * (limit + 0.2) / 2.0, box, cam.global_basis, 256):
		var v := f.global_position - from
		var along := v.dot(fwd)
		if not f in held and along > 0.2 and along < limit and (v - fwd * along).length() < assist:
			assist = (v - fwd * along).length()
			best = f
	return best if best else c


## E : utilise ce qui est visé (bouton, poste, écran, levier : PlayerUse) ou ramasse la pépite visée avec les gants ;
## seau en main, il la ramasse, ou se vide s'il n'y en a pas.
func _grab() -> void:
	_grab_hold = 0.0
	var c := _aim()
	if pointer.is_valid() and not BossFlee.armed(c):
		pointer.call()
		return
	if PlayerUse.activate(self, c if c else PlayerUse.far_screen(self), "grab"):  # comme l'action principale
		return
	if tool == Tool.BUCKET:
		if bucket.catch().is_empty():
			bucket.pour()
		else:
			bucket.scoop(true)
	elif not Gloves.collect(self, c):  # rien de visé, ou pas une pépite : les mains se vident
		held.clear()


## Marche : gravité (saut court si la touche est lâchée), entrées, posture et élan (PlayerMovement).
func _walk(delta: float) -> void:
	var on_floor := is_on_floor()
	if not on_floor:
		var g := gravity
		if velocity.y < 0.0:
			g *= FALL
		elif not motion.flung and (locked or menu_open or not Input.is_action_pressed("jump")):
			g *= SHORT_HOP
		velocity.y -= g * delta
	var dir := Vector3.ZERO
	var want_crouch := false
	var jump := false
	if not locked and not menu_open and not motion.pushing() and not emotes.pinned():
		var v := Input.get_vector("left", "right", "forward", "back")
		if not inverted.is_empty():
			v = Vector2.ZERO
			for k in MOVES.size():
				v += inverted[k] * Input.get_action_strength(MOVES[k])
			v = v.limit_length(1.0)
		dir = global_basis * Vector3(v.x, 0, v.y)
		want_crouch = Input.is_action_pressed("crouch")
		jump = Input.is_action_just_pressed("jump") and on_floor and not grounded
		if jump:
			moved.emit("jump")
			world.sfx.ui("jump", -14.0)
		elif Input.is_action_just_pressed("crouch"):
			moved.emit("crouch")
	var was_sliding := motion.sliding
	var was_crouching := motion.crouching
	motion.step(self, delta, dir, want_crouch, jump, on_floor)
	motion.steer(self, delta)
	if motion.sliding and not was_sliding:
		world.sfx.ui("slide", -18.0)
	elif motion.crouching and not was_crouching:
		world.sfx.ui("crouch", -16.0)  # le saut à l'envers


## Vol piloté par une épreuve (drive, FlightTrial) : elle rend la vitesse d'après la direction voulue (à plat, dans le
## repère du regard) et la montée (saut : +1, accroupi : -1) ; ni gravité ni posture.
func _fly(delta: float) -> void:
	var v := Vector2.ZERO
	var lift := 0.0
	if not locked and not menu_open:
		v = Input.get_vector("left", "right", "forward", "back")
		lift = Input.get_action_strength("jump") - Input.get_action_strength("crouch")
		if Input.is_action_just_pressed("crouch"):
			moved.emit("crouch")  # les épreuves le suivent aussi en vol (aide « s'accroupir »)
	velocity = drive.call(global_basis * Vector3(v.x, 0, v.y), lift, delta)


func _process(delta: float) -> void:
	cine.smooth(self, delta)


func _physics_process(delta: float) -> void:
	cooldown -= delta
	if cine.on and not locked and not menu_open and Input.is_action_just_pressed("jump"):
		cine.tap(self)
	if cine.flying:
		cine.fly(self, delta)
	elif drive.is_valid():
		_fly(delta)
	else:
		_walk(delta)
	move_and_slide()
	motion.rebound(self)
	auto.tick(self, delta)
	# Clics maintenus : aspirer, expulser en rafale, ou frapper au rythme du cooldown (comme en cliquant).
	if not Input.is_action_pressed("hit"):
		_shots = 0
	if not locked and cramp <= 0.0 and not is_instance_valid(grabbed) and not pointer.is_valid() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not deploy.steady():
			pass  # outil en train de sortir ou de rentrer
		elif tool == Tool.VACUUM and Input.is_action_pressed("alt"):
			vac.suck()
		elif tool == Tool.VACUUM and Input.is_action_pressed("hit") and held.is_empty() and not PlayerUse.usable(target):
			if _shots == 0:
				cooldown = maxf(cooldown, 0.0)  # au repos le compte a filé : pas de rafale de rattrapage
				_send_t = 0.0
			var burst := 0
			while cooldown <= 0.0 and burst < SEND_BURST:  # plusieurs tirs par image si la cadence dépasse les images
				vac.expel()
				var gap := send_gap(_send_t)
				cooldown += gap
				_send_t += gap
				_shots += 1
				burst += 1
		elif tool == Tool.PICKAXE and held.is_empty() and Input.is_action_pressed("hit"):
			_use()
		elif tool == Tool.BUCKET and Input.is_action_pressed("hit") and held.is_empty() and not PlayerUse.usable(target):
			bucket.pour()  # maintenu : il reste renversé, lâché il se redresse
		elif tool == Tool.BUCKET and bucket.pouring and Input.is_action_pressed("grab"):
			bucket.pour()  # E sans rien à prendre : versement maintenu de même
		elif tool == Tool.BUCKET and (Input.is_action_pressed("alt") or Input.is_action_pressed("grab")):
			bucket.hold(delta)
		# E maintenu : les gants continuent de ramasser ce qu'on vise, toutes les 0,15 s.
		if Input.is_action_pressed("grab") and tool != Tool.BUCKET:
			_grab_hold += delta
			if _grab_hold > 0.25:
				_grab_hold = 0.1
				Gloves.collect(self, _aim())
	Gloves.carry(self)
	trauma = maxf(trauma - delta * _fade, 0.0)
	var s := trauma * trauma * 0.06
	cam.h_offset = randf_range(-s, s)
	cam.v_offset = randf_range(-s, s)
	cam.fov = Settings.get_value("fov")
	var aimed := _aim()
	if aimed != target:  # la pépite visée (ou détectée) est cernée de blanc
		if is_instance_valid(target) and target is Fragment:
			target.mark(false)
		if aimed is Fragment:
			aimed.mark(true)
	target = aimed
	hud.hint = "" if locked else tr("HINT_CRAMP") if cramp > 0.0 else PlayerHints.for_target(self, target)
