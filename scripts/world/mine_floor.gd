class_name MineFloor
extends Node3D
## Racine du jeu : construit les étages depuis les données (salle, étage de maintenance, stations,
## grille), gère les coups, les fragments et la chute des dalles. Les étages sont empilés dans la gaine (Shaft),
## mur de la gaine en z = 0 ; seuls l'étage courant (`level`) et, pendant une montée, celui qu'on quitte existent.
## Un étage de boss n'a pas de grille : un extracteur géant, et l'épreuve du boss (BossTrial) tant qu'il vit.

const CELL := 1.0
const ROOM_SCALE := 3.0  # salles trois fois plus grandes au sol
## Demi-côté de la salle, le même dans toutes les phases : celle de la phase 1 (grille 3 et sa marge, ×ROOM_SCALE). Les
## grilles plus grandes des phases suivantes (jusqu'à 13×13) y prennent la place, volontairement.
const ROOM_HALF := (3 * CELL / 2.0 + 5.0) * ROOM_SCALE
const HEIGHT := 10.0  # hauteur sous plafond
const ROOF := HEIGHT + 7.5  # haut de l'étage de maintenance, au-dessus du plafond, à toutes les phases (plus haut sur un boss : Shaft.roof)
## Calque visuel de l'étage de maintenance, noir : seule sa lampe l'éclaire. Les lampes de la salle ont le
## masque ROOM_LIGHTS, ses matériaux ignorent la lumière ambiante (paramètre dark).
const DARK := 2
## Calque de l'intérieur de la cabine, porte fermée (Elevator.seal) : les lampes sont sans ombres et traverseraient
## ses parois ; seule sa lampe l'éclaire alors.
const CABIN := 4
const ROOM_LIGHTS := 0xFFFFF & ~DARK & ~CABIN
const TUNNEL := 70.0  # longueur du tunnel des tapis roulants : son origine se perd dans le noir
const QUEUE := 40  # blocs en file par tapis
const NUB := 0.16  # taille d'un carré de butin (= un fragment)
const GREY := Color(0.46, 0.46, 0.48)  # la roche des blocs ; le minerai se lit aux pépites qui dépassent

var blocks: Blocks
var level: Node3D
var level_floor := 0
var outer_doors := []  # battants gauche et droit de la porte palière
var flicker := 1.0  # facteur courant des lampes qui grésillent (0 à 1)
var player := Player.new()
var hud := Hud.new()
var elevator := Elevator.new()
var menu := PauseMenu.new()  # menu d'Échap, ouvert au lancement (partie en pause derrière)
var pool: Array[Fragment] = []  # toutes les pépites créées : pool[f.slot] == f (FragmentPool)
var free_slots: Array[Fragment] = []  # libres, prêtes à resservir
var frags := FragmentPool.new(self)  # sortie plafonnée, recherches par requête physique
var rng := RandomNumberGenerator.new()
var _old_level: Node3D
var lamps := []  # lampes de l'étage de maintenance, qui grésillent
var _flicker := 0.0
var collector: Collector
var extractor: Extractor
var board: Board  # grand écran de la salle (pas des voisines)
var storage: StorageCollector  # collecteur de stockage de la salle, hors service pendant un boss
var terminal: Terminal  # terminal de la salle (pas des voisines)
var dispenser: Dispenser  # zone de livraison de la borne : pépites des missions
var roombots: Roombots  # robots ramasseurs de la salle (pas au 0 ; éteints pendant un boss)
var items: Items  # outils posés dans la salle (pas au 0)
var outdoors: Surface  # le 0, quand c'est l'étage construit
var call_button: StaticBody3D  # bouton d'appel de la porte palière, éteint quand l'ascenseur est hors tension
## Lumières de la salle (bandeaux du plafond, balisage au sol) : RoomLights les colore (boss) ou les éteint (épreuve).
var rig := {}
var look := Look.new(self)  # rendu : matériaux, détails, environnement
var sfx := Sfx.new(self)  # bruitages
var music := Music.new(self)
var trials := Trials.new(self)  # épreuves de salle (à partir du -9)
var bonuses := Bonuses.new(self)  # bonus de la salle (dès le -22 de la phase 2)
var needs := NeedsRunner.new(self)  # besoins vitaux (phase 2)
var feed := NetFeed.new()  # ce que notre salle envoie aux autres joueurs (multijoueur)
var holos := Holograms.new()  # les autres joueurs en hologramme dans notre salle (multijoueur)
var cams := SecurityCams.new()  # caméras de surveillance : une seule allumée, qui suit le joueur
## Pendant la construction d'une salle voisine (Neighbors) : son joueur (nom, argent, sac, côté du mur commun).
## Les postes s'y construisent en simple décor : rien ne tourne, peu de lumières.
var rival := {}
var post: CanvasLayer  # vignette et grain de la DA
var env: Environment
var _meshes := {}
var _shapes := {}


func _ready() -> void:
	add_child(LoadingScreen.new())  # le monde reste en pause derrière le logo le temps du chargement
	Settings.changed.connect(look.refresh)
	Cosmetics.changed.connect(_on_skins)
	rng.randomize()
	ArtStyle.build_environment(self)
	CelShading.outlines(self)
	player.world = self
	player.hud = hud
	hud.player = player  # avant son entrée : le panneau d'information et le repère s'en servent
	add_child(hud)
	var console := AdminConsole.new()  # console de développement (² ou F1), gardée dans les versions exportées ;
	console.world = self  # avant la cabine et le joueur : le DLC simulé qu'elle charge décide de leurs skins
	add_child(console)
	add_child(elevator)  # avant le joueur : la cabine bouge avant lui à chaque frame physique
	elevator.setup(self)
	add_child(cams)
	cams.setup(self)
	add_child(player)
	add_child(sfx)  # avant l'étage : sa construction fait déjà du bruit (largage)
	build_level(GameState.floor_num)
	add_child(music)  # après l'étage : elle lit la salle et le joueur
	add_child(trials)
	add_child(bonuses)
	add_child(MarketSync.new(self))  # cours du marché, commun au groupe
	add_child(needs)
	add_child(feed)
	feed.setup(self)
	add_child(holos)
	holos.setup(self)
	look.apply()
	menu.world = self
	add_child(menu)
	var tools := ToolInventory.new()  # inventaire des outils (Tab)
	tools.world = self
	add_child(tools)
	add_child(GameCursor.new())  # jamais la souris de l'OS : la pioche du jeu partout
	add_child(WorldWatch.new(self))  # logs d'analyse (démo et bêta fermée)
	menu.open(true, WelcomeScreen.first())


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("debug_reset") and DevFile.unlocked:  # raccourci de debug : derrière le mot de passe
		GameState.reset()
		restart()


## Reconstruit le monde d'après la partie chargée (sauvegarde changée, effacée ou remise à zéro).
func restart() -> void:
	trials.sync.drop()  # une épreuve commune reçue appartenait à l'autre partie
	MissionPace.reset()
	if is_instance_valid(_old_level) and _old_level != level:  # rechargée pendant un trajet
		_old_level.free()
	CabinPower.restore(elevator)
	player.pick.refresh()
	if not player.tool in player.unlocked_tools():  # l'outil en main n'est pas sur soi dans cette partie
		player.empty_hands()
	elevator.build_shaft()  # la phase a pu changer, et la hauteur de la gaine avec
	build_level(GameState.floor_num)


## Skin porté changé (terminal, console) : salle et outils rhabillés sur place.
func _on_skins() -> void:
	RoomSkin.refresh(self)
	CabinSkin.refresh(elevator)
	player.reskin()
	if is_instance_valid(items):
		items.reskin()
	get_tree().call_group("skin_icons", "queue_redraw")


## Saison du jour (ou forcée, console) : à son entrée, son skin de salle se porte (Cosmetics) et sa carte s'affiche ;
## live : salle et outils se rhabillent tout de suite.
func season_check(live: bool) -> void:
	Cosmetics.check_unlocks()  # skins gagnés à un boss (partie chargée, phase passée)
	var k := Cosmetics.check_season()
	if k == 2:
		hud.info.push(InfoPanel.card(tr("TIP_SEASON_" + Cosmetics.season.to_upper()), tr("TIP_SEASON_TEXT"),
			SkinArt.new("room", Cosmetics.season), 12.0, true))
	if k > 0 and not live:  # la salle va se construire à ses couleurs ; la cabine, elle, reste : on la rhabille
		CabinSkin.refresh(elevator)
	if live:
		Cosmetics.changed.emit()


## Bouton d'appel de la porte palière : orange allumé, ou éteint (ascenseur hors tension pendant un boss).
func light_call_button(on: bool) -> void:
	if is_instance_valid(call_button):
		var fleeing := BossFlee.armed(call_button)  # boss : rouge et allumé, même hors tension
		var c := BossFlee.COLOR if fleeing else RoomBuilder.CALL_COLOR
		(call_button.get_child(0) as MeshInstance3D).material_override = material(c, true) if on or fleeing else material(c.darkened(0.75))


## Pépites tombées hors du monde : rendues au pool, par tranches (FragmentPool.check_falls).
func _physics_process(_delta: float) -> void:
	frags.check_falls()


## Lampe orange de l'étage de maintenance, en panne : presque éteinte, elle clignote sans cesse, par salves irrégulières.
func _process(delta: float) -> void:
	if not is_instance_valid(outdoors):  # temps passé à l'étage (Registre)
		GameState.journal.spend(GameState.phase, GameState.floor_num, delta)
	MissionPace.clock += delta
	_flicker -= delta
	if _flicker > 0.0:
		return
	var dark := randf() < 0.3
	_flicker = randf_range(0.3, 1.4) if dark else randf_range(0.04, 0.14)
	flicker = 0.06 if dark else [0.0, 0.5, 1.0, 1.0].pick_random()
	lamps = lamps.filter(func(l): return is_instance_valid(l))
	for l in lamps:
		l.light_energy = l.get_meta("base") * flicker


## Aplat de couleur dans les deux modes (voir Look) ; dark : sans lumière ambiante (étage de maintenance).
func material(c: Color, glow := false, dark := false) -> StandardMaterial3D:
	return look.material(c, glow, dark)


## Surface texturée (voir Look et ArtStyle.SURFACES) ; dark : sans lumière ambiante (étage de maintenance).
func surface(kind: String, c: Color, vertex := false, dark := false) -> ShaderMaterial:
	return look.surface(kind, c, vertex, dark)


func cube(size: float) -> BoxMesh:
	if not _meshes.has(size):
		var b := BoxMesh.new()
		b.size = Vector3.ONE * size
		_meshes[size] = b
	return _meshes[size]


func shape(size: float) -> BoxShape3D:
	if not _shapes.has(size):
		var s := BoxShape3D.new()
		s.size = Vector3.ONE * size
		_shapes[size] = s
	return _shapes[size]


## Pavé statique avec collision, ajouté à parent.
func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	var sh := BoxShape3D.new()
	sh.size = size
	var col := CollisionShape3D.new()
	col.shape = sh
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(mi)
	body.add_child(col)
	parent.add_child(body)
	return body


## Construit l'étage f à sa hauteur. keep = montée en ascenseur : l'ancien étage reste jusqu'à l'arrivée,
## le joueur et la cabine ne sont pas replacés.
func build_level(f: int, keep := false) -> void:
	bonuses.stop(true)
	if level and not keep:
		level.free()
		for fr in pool:
			fr.deactivate()
	level_floor = f
	rig = {}
	season_check(false)
	outdoors = null
	roombots = null
	items = null
	# Skins aléatoires : nouvelle salle (construite ci-dessous au nouveau skin, ses Roombots et outils posés aussi).
	if player.deploy.restyle(Cosmetics.reroll.bind(Cosmetics.lists().filter(func(l): return l != "elevator"))):
		get_tree().call_group("skin_icons", "queue_redraw")
	if Economy.is_surface(f):  # le 0 : pas un étage de mine, on n'y arrive qu'en montant (keep)
		level = Node3D.new()
		level.position = Vector3(0, Shaft.floor_y(f), 0)
		add_child(level)
		outdoors = Surface.new(self)
		level.add_child(outdoors)
		outer_doors = []
		return
	var n := Economy.grid_size(f)
	var r := ROOM_HALF
	var boss := Economy.is_boss(f)
	var intro := GameState.intro and f == int(Economy.data.floor_min) and GameState.phase == 1 and not keep
	# Étage découvert, ou fond d'une nouvelle phase (Comeback) : éteint jusqu'à la sortie de la cabine (Arrival).
	var dark := not intro and (Arrival.pending(f) or GameState.comeback and not boss)
	level = Node3D.new()
	level.position = Vector3(0, Shaft.floor_y(f), r)
	add_child(level)
	RoomBuilder.room(self, f, n, r, true)
	Maintenance.build(self, f, n, r)
	extractor = Extractor.new()
	level.add_child(extractor)
	extractor.setup(self, Extractor.reach(f, n, r), boss)
	GridSpots.build(self, Extractor.reach(f, n, r), r, boss)
	blocks = Blocks.new(self, Economy.grid_size(f - 1), f - 1) if boss else Blocks.new(self, n, f)
	var marks := FloorLights.marks(f)  # côté du carré des croix au sol
	FloorLights.build(self, marks)
	Carpet.build(self, f, marks, r)
	collector = RoomBuilder.stations(self, r)
	roombots = Roombots.build(self, marks, r)  # éteints sur un boss tant qu'il n'est pas battu
	items = Items.build(self, marks)
	RoomSkin.apply(self, f, r)  # décor du skin de la salle (saison, DLC)
	Neighbors.build(self, n, r)
	if not keep:
		GameState.leave_kicked()  # étage changé sans l'ascenseur (console, sauvegarde)
	if boss and (GameState.boss_beaten(f) or GameState.kicked == f):
		BossTrial.idle(self)
		Toolbox.place(self, f)  # phase 2, -1 : le cœur du boss, la caisse à outils
	elif boss:
		level.add_child(BossTrial.new(self))
	if not keep:
		elevator.place(level.position.y, outer_doors)
		# Arrivée par l'ascenseur (position non sauvegardée), dos au fond : l'étage au-dessus de la porte est en vue.
		player.cine.land(player)
		player.global_position = arrival_point()
		player.rotation = Vector3(0, PI, 0)
		if intro:
			level.add_child(Tutorial.new(self))  # nouvelle partie : cabine close, salle éteinte, puis objectifs
		else:
			elevator.intro()
			if GameState.tutorial < Tutorial.STEPS.size():
				level.add_child(Tutorial.new(self))  # tutoriel repris à son étape
			else:
				InfoTips.crouch_later(self)  # partie rechargée avant l'astuce de l'accroupi
		player.cam.rotation = Vector3.ZERO
		player.velocity = Vector3.ZERO
	if GameState.comeback and not boss:
		level.add_child(Comeback.new(self))  # tombé au fond de la phase suivante : « Déjà de retour ? »
	if dark:
		level.add_child(Arrival.new(self))  # après Comeback : son message attend l'allumage, écran noir
	if not boss and not intro and not dark:  # premier bloc à l'entrée du joueur (Tutorial, Arrival)
		blocks.drop(blocks.field.empty_cells())
	if f == int(Economy.data.last_floor) and rival.is_empty():  # le 0 se prépare déjà, par tranches (SurfacePrep)
		_after(2.0, func(): SurfacePrep.start(self))
	EditionEnd.watch(self)  # démo et bêta fermée : la partie s'arrête à la sortie de la cabine
	if not keep:
		_after(4.0, func(): SaveShot.take(self))  # vignette de la sauvegarde, une fois les blocs tombés
		_missions()


## Départ de l'ascenseur : l'étage courant se fige, l'étage d'arrivée est construit.
func prepare_floor(f: int) -> void:
	_old_level = level
	_old_level.process_mode = Node.PROCESS_MODE_DISABLED
	build_level(f, true)


## Étage traversé sans arrêt : seulement sa coque (salle vide, mur de la gaine, porte palière, étage de maintenance),
## pour ce qu'on voit depuis la cabine. Rien n'y est chargé ; l'ascenseur la libère une fois passé.
func build_shell(f: int) -> Node3D:
	var keep := [level, outer_doors, call_button, rig]  # le constructeur de salle les remplace
	var n := Economy.grid_size(f)
	var r := ROOM_HALF
	level = Node3D.new()
	level.position = Vector3(0, Shaft.floor_y(f), r)
	add_child(level)
	rig = {}  # les lumières de la coque ne remplacent pas celles de l'étage
	RoomBuilder.room(self, f, n, r)
	Maintenance.build(self, f, n, r)
	var shell := level
	level = keep[0]
	outer_doors = keep[1]
	call_button = keep[2]
	rig = keep[3]
	return shell


## Arrivée : l'ancien étage et toutes ses pépites disparaissent (la cabine a avalé les siennes au départ).
func finish_ride() -> void:
	_old_level.free()
	for f in pool:
		if f.active:
			f.deactivate()
	elevator.outer = outer_doors
	if outdoors:  # le 0 : rien n'y est sauvegardé (Surface)
		return
	_after(4.0, func(): SaveShot.take(self))
	GameState.floor_num = level_floor
	GameState.leave_kicked()
	if level_floor > GameState.max_floor:  # nouvel étage : son objectif attend que la porte s'y referme (Elevator)
		GameState.max_floor = level_floor
		GameState.objective_seen = false
	if GameState.tutorial < Tutorial.STEPS.size():  # monté en plein tutoriel : il suit le joueur
		level.add_child(Tutorial.new(self))
	_missions()
	GameState.save_game()


func _missions() -> void:
	Missions.arrive()
	InfoTips.missions(self)


## Place du joueur à son arrivée par l'ascenseur, dans la cabine (aussi : console, respawn).
func arrival_point() -> Vector3:
	return Vector3(0, level.position.y + 0.1, Elevator.CABIN_Z - Elevator.HALF.z + 0.58)


## Appelle fn après sec secondes, sauf si l'étage a été reconstruit ou figé entre-temps.
func _after(sec: float, fn: Callable) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.autostart = true
	t.wait_time = sec
	t.timeout.connect(fn)
	t.timeout.connect(t.queue_free)
	level.add_child(t)


## Nouvelle pépite (n fusionnées en elle, de valeur totale value) ; null si, plafond atteint, elle s'est fondue dans
## une autre (FragmentPool.spawn).
func spawn_fragment(m: String, value: float, pos: Vector3, vel: Vector3, n := 1) -> Fragment:
	return frags.spawn(m, value, pos, vel, n)


## Pépites actives dans le rayon, de la plus proche à la plus lointaine.
func fragments_near(pos: Vector3, radius: float, most := 512) -> Array:
	return frags.near(pos, radius, most)


## Plafond abaissé (graphismes) : les pépites en trop, les plus anciennes d'abord, partent en poussière.
func trim_fragments() -> void:
	frags.trim()


## Poussière à une position globale.
func dust(pos: Vector3, c: Color) -> void:
	var p := CPUParticles3D.new()
	p.mesh = cube(0.05)
	p.material_override = material(c)
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 10
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 70
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.position = pos
	p.finished.connect(p.queue_free)
	add_child(p)
	p.emitting = true
