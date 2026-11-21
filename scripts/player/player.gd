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
const SENS := 0.0025
const THROW := 9.0
const SHAKE_FADE := 1.5  # amortissement par défaut du tremblement (par seconde)
const SHAKE_MAX := 2.0  # tremblement le plus fort accepté (1 : chute de l'ascenseur)
const TARGETS := 8  # calque des cibles de la pioche que rien ne heurte (pépites rouges du boss : on_hit)

enum Tool { NONE, PICKAXE, BUCKET, VACUUM }
const TOOL_IDS := {"pickaxe": Tool.PICKAXE, "bucket": Tool.BUCKET, "vacuum": Tool.VACUUM}

signal moved(kind: String)  ## saut ("jump") ou accroupissement ("crouch") : les événements les suivent

var world: MineFloor
var hud: Hud
var tool := Tool.NONE
var held: Array[Fragment] = []  # pépites portées à la main (autant que la prise des gants)
var target: Object  # ce que vise le réticule, mis à jour à chaque frame physique
var grabbed: Object  # levier tenu par le clic gauche (grab), jusqu'au relâchement (release)
var vac := VacuumGun.new()
var bucket := Bucket.new()
var locked := false
var menu_open := false  # menu d'Échap ouvert (PauseMenu) : le joueur ne bouge plus, le jeu continue
var motion := PlayerMovement.new()  # posture, glissade, élan en l'air
var inverted := false  # contrôles inversés (PressureEvent) : avant et arrière, gauche et droite ; pas la caméra
var cooldown := 0.0
var _send_hold := 0.0  # durée de l'action principale maintenue : l'envoi accélère
var _grab_hold := 0.0  # durée de E maintenu : les gants continuent de ramasser
var trauma := 0.0
var _fade := SHAKE_FADE  # amortissement du tremblement en cours (par seconde)
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var cam := Camera3D.new()
var pick := Pickaxe.new()


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	add_child(motion.col)
	cam.position.y = 1.6
	cam.near = 0.05
	cam.fov = 75
	add_child(cam)
	cam.add_child(pick)
	pick.build(world)
	cam.add_child(vac)
	vac.build(self)
	cam.add_child(bucket)
	bucket.build(self)
	PlayerShadow.new().setup(self)  # après les outils, dont elle reprend les gestes
	equip(Tool.PICKAXE)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Équipe l'outil, ou le range s'il est déjà en main. Le seau et l'aspirateur se débloquent au terminal.
func equip(t: Tool) -> void:
	if not t in unlocked_tools():
		return
	tool = Tool.NONE if tool == t else t
	show_tools(true)


## Mains vides (nouvelle partie : le joueur prend lui-même sa pioche).
func empty_hands() -> void:
	tool = Tool.NONE
	show_tools(not locked)


## Molette (si activée dans les paramètres, souris capturée) : outil suivant vers le bas, précédent vers le haut,
## parmi ceux débloqués et en boucle ; elle ne range jamais l'outil.
func _scroll(step: int) -> void:
	if not Settings.get_value("scroll_tools") or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var tools := unlocked_tools()
	var i := tools.find(tool)
	tool = tools[posmod(i + step, tools.size())] if i >= 0 else (tools[0] if step > 0 else tools[-1])
	show_tools(true)


## Outils débloqués, dans l'ordre des emplacements (touches tool_1 à tool_3, réglé dans l'inventaire).
func unlocked_tools() -> Array:
	return GameState.tool_slots().map(func(id): return TOOL_IDS[id])


## Touche d'emplacement : son outil, s'il en a un.
func equip_slot(i: int) -> void:
	var tools := unlocked_tools()
	if i < tools.size():
		equip(tools[i])


## Action de l'emplacement de l'outil (pour l'aide), celle du premier s'il est verrouillé.
func slot_action(t: Tool) -> String:
	return "tool_%d" % (maxi(unlocked_tools().find(t), 0) + 1)


## Outil en main et HUD visibles ou non (masqués en vue écran).
func show_tools(on: bool) -> void:
	pick.visible = on and tool == Tool.PICKAXE
	bucket.visible = on and tool == Tool.BUCKET
	vac.visible = on and tool == Tool.VACUUM
	hud.visible = on


func swing_cooldown() -> float:
	return Economy.data.swing_cooldown / GameState.value("swing")


## Cadence d'envoi de l'aspirateur en fragments/s : x au début du clic maintenu, y à pleine vitesse.
func send_rates() -> Vector2:
	var top := GameState.value("send")
	return Vector2(top * Economy.data.send_min_ratio, top)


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
		rotate_y(-d.x)
		cam.rotation.x = clampf(cam.rotation.x - d.y, -1.5, 1.5)
	elif e.is_action_released("hit") and is_instance_valid(grabbed):
		grabbed.release()
		grabbed = null
	elif locked:
		return
	elif e.is_action_pressed("toggle_hud"):
		Settings.set_value("hud", not Settings.get_value("hud"))
	elif e.is_action_pressed("hit"):
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			_use(true)
	elif e.is_action_pressed("grab"):
		_grab()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("tool_1"):
		equip_slot(0)
	elif e.is_action_pressed("tool_2"):
		equip_slot(1)
	elif e.is_action_pressed("tool_3"):
		equip_slot(2)
	elif e.is_action_pressed("alt") and tool == Tool.BUCKET:
		bucket.pour()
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
	# Pépite visée : l'action principale la ramasse aussi (pas avec l'aspirateur, qui expulse ; avec la pioche, seulement
	# la pépite touchée par le rayon, pas celle qu'aide à viser la détection, pour ne pas voler les coups aux blocs).
	var nub: Fragment = target as Fragment if is_instance_valid(target) else null  # le bloc visé a pu être cassé
	if nub and tool == Tool.BUCKET:  # au seau (maintenu : voir _physics_process)
		if from_press:
			bucket.scoop(nub, true)
		return
	if from_press and nub and tool != Tool.VACUUM and (tool == Tool.NONE or not held.is_empty() \
			or _ray(1 | Fragment.LAYER).get("collider") == nub) and Gloves.collect(self, nub):
		return
	if not held.is_empty():
		if from_press:
			Gloves.throw(self)
		return
	var hit := _ray(1 | TARGETS)
	if hit.is_empty() and from_press:  # rien à portée de main : un écran visé de plus loin (grand écran) se clique
		for screen in get_tree().get_nodes_in_group("far_screens"):
			if screen.hovering():
				screen.click()
				return
	if from_press and not hit.is_empty() and hit.collider.has_method("grab"):
		grabbed = hit.collider
		grabbed.grab()
		return
	if not hit.is_empty() and hit.collider.has_method("click"):
		if from_press:
			hit.collider.click()
		return
	if not hit.is_empty() and hit.collider.has_meta("press"):  # boutons (ascenseur, micro-ondes) : au clic seulement
		if from_press:
			_press(hit.collider)
		return
	# Pas d'animation dans le vide : on ne frappe que si un bloc est visé, ou ce qui se frappe (on_hit : Callable qui
	# reçoit le point touché).
	if tool != Tool.PICKAXE or cooldown > 0.0 or hit.is_empty() or not (hit.collider.has_meta("cell") or hit.collider.has_meta("on_hit")):
		return
	cooldown = swing_cooldown()
	pick.swing()
	if hit.collider.has_meta("on_hit"):
		hit.collider.get_meta("on_hit").call(hit.position)
	else:
		world.blocks.hit(hit.collider, hit.position)
	shake(0.25)


## Ce que vise le réticule. Avec la détection des gants, une pépite proche du rayon (jusqu'au premier obstacle)
## compte comme visée ; sans elle, il faut viser la pépite elle-même.
func _aim() -> Object:
	var hit := _ray(1 | Fragment.LAYER)
	var c: Object = hit.get("collider")
	var assist := GameState.value("grab_assist")
	if c is Fragment or assist <= 0.0 or held.size() >= int(GameState.value("grab")):
		return c
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var limit: float = from.distance_to(hit.position) if c else REACH
	var best: Fragment = null
	for f in world.pool:
		var v := f.global_position - from
		var along := v.dot(fwd)
		if f.active and not f in held and along > 0.2 and along < limit and (v - fwd * along).length() < assist:
			assist = (v - fwd * along).length()
			best = f
	return best if best else c


## E : utilise ce qui est visé (terminal, bouton…) ou ramasse la pépite visée avec les gants ; seau en main, il la
## ramasse, ou se vide s'il n'y en a pas.
func _grab() -> void:
	_grab_hold = 0.0
	var c := _aim()
	if c and c.has_method("click"):
		c.click()
	elif c and c.has_method("interact"):
		c.interact()
	elif c and c.has_meta("on_press"):
		_press(c)
	elif c and c.has_meta("press"):
		pass  # bouton d'ascenseur : action principale
	elif tool == Tool.BUCKET:
		if c is Fragment:
			bucket.scoop(c, true)
		else:
			bucket.pour()
	elif not Gloves.collect(self, c):  # rien de visé, ou pas une pépite : les mains se vident
		held.clear()


## Enfonce un bouton : le sien (on_press) ou celui de l'ascenseur.
func _press(c: Node3D) -> void:
	_push(c)
	if c.has_meta("on_press"):
		c.get_meta("on_press").call()
	else:
		world.elevator.press(c.get_meta("press"))


## Effet poussoir : le bouton s'enfonce le long de sa normale "out" puis revient.
func _push(body: Node3D) -> void:
	if not body.has_meta("rest"):
		body.set_meta("rest", body.position)
	var rest: Vector3 = body.get_meta("rest")
	body.position = rest - body.get_meta("out", Vector3.ZERO) * 0.02
	body.create_tween().tween_property(body, "position", rest, 0.15)


## Le réticule vise un bouton : l'action principale l'enfonce au lieu d'aspirer.
## Vise un bouton, un écran ou un levier : l'action principale y sert, l'aspirateur n'expulse pas.
func _on_button() -> bool:
	return is_instance_valid(target) and (target.has_meta("press") or target.has_method("click") or target.has_method("grab"))


func _physics_process(delta: float) -> void:
	cooldown -= delta
	var on_floor := is_on_floor()
	if not on_floor:
		var g := gravity
		if velocity.y < 0.0:
			g *= FALL
		elif locked or menu_open or not Input.is_action_pressed("jump"):
			g *= SHORT_HOP
		velocity.y -= g * delta
	var dir := Vector3.ZERO
	var want_crouch := false
	var jump := false
	if not locked and not menu_open:
		var v := Input.get_vector("left", "right", "forward", "back")
		if inverted:
			v = -v
		dir = global_basis * Vector3(v.x, 0, v.y)
		want_crouch = Input.is_action_pressed("crouch")
		jump = Input.is_action_just_pressed("jump") and on_floor
		if jump:
			moved.emit("jump")
			world.sfx.ui("jump", -14.0)
		elif Input.is_action_just_pressed("crouch"):
			moved.emit("crouch")
	var was_sliding := motion.sliding
	var was_crouching := motion.crouching
	motion.step(self, delta, dir, want_crouch, jump, on_floor)
	if motion.sliding and not was_sliding:
		world.sfx.ui("slide", -18.0)
	elif motion.crouching and not was_crouching:
		world.sfx.ui("crouch", -16.0)  # le saut à l'envers
	move_and_slide()
	# Clics maintenus : aspirer, expulser en rafale, ou frapper au rythme du cooldown (comme en cliquant).
	if not Input.is_action_pressed("hit"):
		_send_hold = 0.0
	if not locked and not is_instance_valid(grabbed) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if tool == Tool.VACUUM and Input.is_action_pressed("alt"):
			vac.suck()
		elif tool == Tool.VACUUM and Input.is_action_pressed("hit") and held.is_empty() and not _on_button():
			_send_hold += delta
			if cooldown <= 0.0:
				var rates := send_rates()
				cooldown = 1.0 / lerpf(rates.x, rates.y, minf(_send_hold / float(Economy.data.send_ramp), 1.0))
				vac.expel()
		elif tool == Tool.PICKAXE and held.is_empty() and Input.is_action_pressed("hit"):
			_use()
		elif tool == Tool.BUCKET and (Input.is_action_pressed("hit") or Input.is_action_pressed("grab")):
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
	hud.hint = "" if locked else PlayerHints.for_target(self, target)
