class_name Terminal
extends StaticBody3D
## Terminal (GRUVALT-OS) : machine du milieu de la borne (Kiosk, décor : TerminalDesk), écran cathodique bleu 16:9 au
## fond d'une niche (ScreenUI) ; s'en servir (clic ou E)
## l'allume et place la vue devant lui (TerminalView). Accueil à six cases (TerminalHome) : Améliorations (TerminalUpgrades, contenu des
## onglets : TerminalTabs), Registre (pépites : TerminalOres ; étages : TerminalPrison), Missions (TerminalMissions),
## Cosmétiques (TerminalCosmetics), Archives (TerminalArchives). En haut, le fil d'Ariane (TerminalNav) ; en bas, la description de ce que vise le
## curseur. Pastilles et voyant rouge de la coque pour ce qui est nouveau (TerminalNews), un bip une fois par
## nouveauté quand on est près. L'écran suit l'argent et les pépites en temps réel. Marche/arrêt : TerminalPower.

const RES := Vector2i(512, 288)  # 16:9
const SCREEN := Vector2(1.44, 0.81)  # même densité de pixels qu'en hauteur
const HEAD := Vector3(SCREEN.x + 0.15, SCREEN.y + 0.12, 0.45)  # tête qui porte l'écran
const SCREEN_Y := HEAD.y / 2 + 0.02  # centre de l'écran sur la tête
const ICON := 16  # taille des icônes dans le texte (billet, pépites)
const NEAR := 4.0  # distance au terminal sous laquelle une nouveauté bipe (m)

var world: MineFloor
var screen := ScreenUI.new()
var bar := HBoxContainer.new()  # fil d'Ariane et argent (TerminalNav)
var money: Label
var desc := Label.new()  # barre du bas : description de ce que vise le réticule
var desc_hint := false  # vue écran : la barre du bas vide rappelle Échap maintenu, très pâle
var foot := HBoxContainer.new()  # barre du bas : la description, puis les boutons de la page (TerminalNav.foot)
var content := VBoxContainer.new()
var body: Control  # où les lignes de la page s'ajoutent : content, ou la liste qui défile sous les onglets
var scrolls := {}  # défilement des listes de la page (TerminalKit.scroller), oublié en changeant de page
var quit: Button  # bouton rouge, rempli pendant qu'Échap est tenu (hold)
var path: Array = []  # page : [] l'accueil, ["upgrades"], ["registry", "ores", "copper"]…
var tail := ""  # dernier niveau du fil sans page à lui (onglet d'amélioration, sous-onglet des missions)
var tab := "glove"  # onglet des améliorations
var sub := ""  # sous-onglet ou choix de la page (missions, ascension de la prison, fiche des archives)
var flash := ""  # achat qui vient d'être fait : sa ligne s'illumine à la reconstruction
var flip := {}  # mission réclamée : position des lignes avant, pour qu'elles glissent à la reconstruction (TerminalMissions)
var news := TerminalNews.new()
var state_box: VBoxContainer  # bloc d'état de l'onglet, créé à sa première ligne
var checks: Array[Control] = []  # parts de prix (argent, chaque pépite) : en rouge tant qu'il en manque
var power: TerminalPower
var view: TerminalView  # vue écran : caméra devant l'écran, souris, Échap
var glow := OmniLight3D.new()
var cue := TerminalCue.new()  # repère de ce qu'il faut cliquer (tutoriel)
var _described: Array[Control] = []  # lignes et cases qui portent une description
var _aimed: Control  # celle survolée : son « on_leave » (Callable) à la sortie du survol
var _pending := 0  # 1 : états des boutons à revoir ; 2 : toute la page à reconstruire
var _alert := MeshInstance3D.new()  # voyant rouge : il reste une nouveauté
var _blink: Tween
var _bg := ColorRect.new()
var _rule := ColorRect.new()
var _paper := ScreenWallpaper.new()  # fond d'écran du skin, sous la page
var skin := "concrete"  # skin de la salle (RoomSkin) : couleurs de l'écran (SkinPalettes.SCREENS)


func setup(w: MineFloor) -> void:
	world = w
	TerminalDesk.build(self, w)  # la machine : coque et niche (collisions pan par pan), clavier, gravure
	var head := TerminalDesk.head(self, w)
	skin = RoomSkin.current(w)
	screen.position = Vector3(0, SCREEN_Y, 0.226)
	head.add_child(screen)
	screen.setup(RES, SCREEN, TerminalKit.theme(skin), true)
	power = TerminalPower.new(self, head)
	_alert.mesh = Shapes.box(Vector3(0.03, 0.03, 0.012))
	_alert.material_override = w.material(Color(1.0, 0.12, 0.08), true)
	_alert.position = Vector3(-SCREEN.x / 2 - 0.04, SCREEN_Y + SCREEN.y / 2 - 0.03, 0.226)
	_alert.visible = false
	head.add_child(_alert)
	glow.light_color = SkinPalettes.screen(skin).glow
	glow.light_energy = 0.7
	glow.omni_range = 2.5
	glow.position = Vector3(0, SCREEN_Y, 0.6)
	glow.distance_fade_enabled = true  # sans effet de loin : épargne les pixels du reste de la salle
	glow.distance_fade_begin = 12.0
	glow.distance_fade_length = 4.0
	head.add_child(glow)
	_build_ui()
	if not w.rival.is_empty():  # salle voisine : écran figé, allumé
		power.show()
		set_process(false)
		screen.bake()
		return
	power.show()
	view = TerminalView.new(self)
	var tick := Timer.new()  # écoute des nouveautés, même éteint
	tick.wait_time = 0.5
	tick.autostart = true
	tick.timeout.connect(_announce)
	add_child(tick)
	Settings.changed.connect(_queue.bind(2))
	Cosmetics.changed.connect(_queue.bind(2))
	GameState.money_changed.connect(_queue.bind(1))
	GameState.items_changed.connect(func(): _queue(2 if path == ["upgrades"] and tab in TerminalUpgrades.SHOWS_ITEMS else 0))
	GameState.journal.changed.connect(_on_journal)
	refresh_alert()


## Skin de la salle changé : l'écran, sa lampe et la page reprennent ses couleurs.
func recolor() -> void:
	skin = RoomSkin.current(world)
	var p := SkinPalettes.screen(skin)
	screen.root.theme = TerminalKit.theme(skin)
	_bg.color = p.bg
	_paper.use(skin)
	_rule.color = Color(p.line, 0.35)
	glow.light_color = p.glow
	_queue(2)


func _build_ui() -> void:
	_bg.color = SkinPalettes.screen(skin).bg
	screen.root.add_child(_bg)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.root.add_child(_paper)
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper.use(skin)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	screen.root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	margin.add_child(column)
	bar.add_theme_constant_override("separation", 3)
	bar.custom_minimum_size.y = 18
	column.add_child(bar)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL  # la description reste en bas
	column.add_child(content)
	_rule.color = Color(SkinPalettes.screen(skin).line, 0.35)
	_rule.custom_minimum_size.y = 1
	column.add_child(_rule)
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.custom_minimum_size.y = 18  # vide, elle garde sa hauteur : le trait au-dessus ne bouge pas
	foot.add_child(desc)
	column.add_child(foot)
	screen.root.add_child(cue)  # par-dessus la page
	_refresh()
	_describe_aimed()


func _process(_delta: float) -> void:
	if view:
		view.watch()
	var cam := world.player.cam
	screen.aim(cam.global_position, -cam.global_basis.z, Player.REACH)
	_describe_aimed()


## Une nouveauté pas encore annoncée bipe une fois, dès que le joueur est près du terminal ; la vente recommandée suit.
func _announce() -> void:
	SaleBadge.follow(self)
	if world.player.global_position.distance_to(global_position) < NEAR and TerminalNews.unheard():
		world.sfx.at("synth_terminal_news", screen.global_position, -4.0)  # comme le cours du marché
		GameState.save_game()


## Barre du bas : description de la ligne ou de la case visée (toute sa surface, pas une petite cible), sinon rien.
func _describe_aimed() -> void:
	var p := screen.cursor()
	var text := ""
	var aimed: Control = null
	for c in _described:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			text = c.get_meta("desc")
			aimed = c
			break
	if aimed != _aimed and is_instance_valid(_aimed) and _aimed.has_meta("on_leave"):  # pastille d'une ligne : vue, une fois
		var leave: Callable = _aimed.get_meta("on_leave")
		_aimed.remove_meta("on_leave")
		leave.call()
	_aimed = aimed
	desc.modulate.a = 0.2 if text.is_empty() and desc_hint else 1.0
	if text.is_empty() and desc_hint:
		text = tr("TERM_HOLD_ESC")
	if desc.text != text:
		desc.text = text


## Part d'Échap déjà tenue (0 à 1, TerminalView) : le bouton rouge se remplit d'autant.
func hold(k: float) -> void:
	TerminalNav.hold(self, k)


## c porte la description affichée en bas de l'écran quand le réticule le survole.
func describe(c: Control, text: String) -> void:
	c.set_meta("desc", text)
	_described.append(c)


## S'en servir : il s'allume, la vue se place devant l'écran (TerminalView).
func click() -> void:
	if view:
		view.enter()


func hint() -> String:
	return tr("TERMINAL_NO_POWER" if power.cut else "USE_TERMINAL")


func usable() -> bool:
	return not power.cut


## Page précédente (action secondaire, flèche du fil d'Ariane) ; faux à l'accueil.
func can_back() -> bool:
	return screen.visible and not path.is_empty()


func back() -> bool:
	if not can_back():
		return false
	var up := path.duplicate()
	up.pop_back()
	go(up)
	world.sfx.ui("click", -10.0)
	return true


## Ouvre une page ; ce qu'on y avait vu de nouveau perd sa pastille.
func go(to: Array) -> void:
	path = to
	tail = ""
	sub = ""
	scrolls.clear()
	news.leave()
	_queue(2)


## Regroupe les mises à jour d'une frame (l'argent peut bouger plusieurs fois) : 1 = états des boutons, 2 = tout.
func _queue(level: int) -> void:
	if level <= _pending or not screen.visible:
		return
	if _pending == 0:
		_flush.call_deferred()
	_pending = level


func _flush() -> void:
	var level := _pending
	_pending = 0
	if level >= 2:
		_refresh()
		return
	if money:
		Roll.to(money, GameState.money, UiKit.money)
	for b in content.find_children("*", "Button", true, false):
		if b.has_meta("can"):
			b.disabled = not b.get_meta("can").call()
	for c in checks:
		TerminalKit.tint(c)


## Trouvaille ou mission qui avance : le voyant suit ; la page des missions se refait (pas le Registre, dont la pépite
## qui tourne repartirait de zéro).
func _on_journal() -> void:
	refresh_alert()
	if path == ["missions"]:
		_queue(2)


## Voyant rouge de la coque : il clignote tant qu'il reste une nouveauté (écran éteint compris).
func refresh_alert() -> void:
	if not world.rival.is_empty():
		return
	var on := not TerminalNews.pending().is_empty()
	if on == (_blink != null):
		return
	if _blink:
		_blink.kill()
		_blink = null
	_alert.visible = on
	if on:
		_blink = _alert.create_tween().set_loops()
		_blink.tween_callback(func(): _alert.visible = not _alert.visible).set_delay(0.5)


func _refresh() -> void:
	if not path.is_empty() and (not GameState.available(path[0]) or path.size() > 1 and Edition.locked(str(path[1]))):
		path = []  # page plus ouverte (autre partie chargée, autre édition)
	_described.clear()
	checks.clear()
	TerminalKit.use(skin)
	for c in content.get_children():
		c.free()
	state_box = null
	tail = ""
	body = content
	match path[0] if not path.is_empty() else "":
		"upgrades":
			TerminalUpgrades.build(self)
		"registry":
			TerminalRegistry.build(self)
		"missions":
			TerminalMissions.build(self)
		"archives":
			TerminalArchives.build(self)
		"cosmetics":
			TerminalCosmetics.build(self)
		_:
			TerminalHome.build(self)
	TerminalNav.build(self)
	TerminalNav.foot(self)
	flash = ""
	refresh_alert()
