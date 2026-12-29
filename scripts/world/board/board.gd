class_name Board
extends StaticBody3D
## Écran géant qui couvre presque tout le mur face à l'ascenseur, légèrement incurvé (coque : BoardFrame). Accueil
## (BoardStatus) : nom du joueur, argent (billet), stockage et inventaire, lisibles de loin. Pendant un boss,
## tout l'écran sert à l'alerte (BoardAlert) et les LED de derrière s'allument ; à la bienvenue d'une nouvelle partie
## (Tutorial), aussi ; pendant un bonus de la salle, à BoardBonus ; pendant la course du dino (DinoTrial), au jeu (BoardDino) ; nouvelle Ascension : BoardPhase. En groupe
## (multijoueur), l'accueil devient BoardGroup : liste des joueurs, et caméra de celui qu'on choisit (SpectateView).
## Le nôtre se vise et se clique au réticule de plus loin que la main (REACH, groupe far_screens).

const BOTTOM := 1.5  # hauteur du bas de l'écran
const MARGIN := 3.0  # espace laissé à chaque coin du mur (lit, toilettes)
const PX := 360  # hauteur de l'interface en pixels, quelle que soit la taille de l'écran
const BEZEL := 0.3  # largeur du cadre
const DEPTH := 0.3  # épaisseur de la coque
const GAP := 0.25  # écart au mur au centre, où passent les LED de derrière
const CURVE_HALF := 0.12  # demi-angle de la courbure (rad, ~7°) : très légère, quelle que soit la largeur
const GAIN := 1.25  # luminosité de l'écran (ScreenUI), reprise par les dalles de ColorsTrial
const HOME := ["status", "bonus"]  # accueil, ou bonus en cours
const REACH := 9.0  # portée du réticule sur le grand écran : de loin, pas de partout
const LED_OFF := Color(0.1, 0.1, 0.11, 0.0)  # alpha : éclat de la LED (0 éteinte, 1 allumée)
## LED : couleur par instance du MultiMesh ; allumées (alpha 1), elles dépassent 1 et accrochent le bloom.
const LED_SHADER := """
shader_type spatial;
render_mode unshaded;
void fragment() {
	ALBEDO = COLOR.rgb * mix(1.0, 3.0, COLOR.a);
}
"""

static var _back: GradientTexture2D

var world: MineFloor
var screen := ScreenUI.new()
var dims := Vector2(5.6, 1.9)  # taille de l'écran (m), voir fit()
var res := Vector2i(560, 190)
var rival := {}  # salle voisine : le joueur affiché (nom, argent, sac, stockage), écran figé
var led_mat := ShaderMaterial.new()  # LED de derrière (BoardFrame)
var led_mm: MultiMesh
var led_parity := PackedByteArray()  # 0 ou 1 en alternance le long de chaque rangée de LED
var wall_lights: Array[OmniLight3D] = []
var page := "status"
var rules := {}  # règles d'une épreuve (BoardRules) : text, name
var lost := false  # « ÉCHEC » au bas de l'écran (BoardLost)
## Page d'alerte : texte, couleurs, sous-titre ; words : mots colorés un à un ([texte, couleur]) à la place du texte.
var alert := {"text": "", "bg": Color.BLACK, "fg": Color.WHITE, "sub": "", "words": []}
var dino: DinoRun  # course du dino en cours (DinoTrial), dessinée par BoardDino
var freeze: FreezeTrial  # « 1, 2, 3 soleil » en cours, dessiné par BoardFreeze
var ranking: TrialRanking  # classement d'une épreuve commune, dessiné par BoardRanking
var phase_info := {}  # écran de nouvelle Ascension (BoardPhase) : phase, prestige, bonus, suite
var alert_label: Label
var alert_sub: Label
var alert_words: VBoxContainer
var alert_rect: ColorRect
var alert_rush: BoardRush  # fond qui file (épreuve de la frénésie d'un boss), derrière le texte
var money_label: Label
var stocks: HBoxContainer  # blocs stockage et inventaire de l'accueil
var counting := false  # l'argent affiché est animé (récompense de boss) : on ne le remplace pas
var reward_box: Control  # gain ou perte affiché à côté de l'argent (BoardStatus.reward), le temps de son animation
var _stale := false  # accueil à refaire (groupe) quand le gain affiché aura disparu
var spectate: SpectateView  # caméra du joueur que l'on regarde (en groupe)
var missions_box: Control  # missions épinglées, en haut à droite de l'accueil (BoardMissions)


## Taille de l'écran pour un mur de demi-largeur r : toute la hauteur utile, presque toute la largeur (4:1 au
## plus, pour garder une mise en page lisible).
static func fit(r: float) -> Vector2:
	var h := MineFloor.HEIGHT - BOTTOM - 1.5
	return Vector2(minf(r * 2 - MARGIN * 2, h * 4), h)


func setup(w: MineFloor, size_m: Vector2) -> void:
	world = w
	rival = w.rival
	dims = size_m
	res = Vector2i(roundi(PX * dims.x / dims.y), PX)
	var sh := Shader.new()
	sh.code = LED_SHADER
	led_mat.shader = sh
	BoardFrame.build(self, w)
	leds(false)
	screen.position.z = 0.003
	add_child(screen)
	screen.setup(res, dims, ScreenUI.make_theme(24, Color(0.07, 0.09, 0.13), Color(0.2, 0.27, 0.38), UiKit.TEXT), false,
		radius() - 0.003, GAIN)
	_show(page)
	if not rival.is_empty():
		set_process(false)
		screen.bake()
		return
	GameState.money_changed.connect(_on_money)
	GameState.items_changed.connect(_on_items)
	GameState.journal.changed.connect(_on_journal)
	add_to_group("far_screens")
	for sig in [Net.members_changed, Net.group_changed, w.feed.watchers_changed]:
		sig.connect(_net_refresh)
	Net.member_info_changed.connect(_on_member_info)
	Net.watching_changed.connect(_on_watching)
	if Net.watching:  # étage changé en regardant quelqu'un : sa vue suit sur le nouvel écran
		_on_watching()
	# Page lue au moment de reconstruire : elle a pu changer entre-temps (fin de la cinématique).
	Settings.changed.connect(func(): (func(): _show(page)).call_deferred())


## Rayon de courbure de l'écran (son axe est devant lui).
func radius() -> float:
	return dims.x / (2.0 * CURVE_HALF)


## LED de derrière : toutes de la couleur donnée, ou éteintes ; les lampes du mur suivent.
func leds(on: bool, color := Color(0.4, 0.7, 1.0)) -> void:
	var c := Color(color, 1.0) if on else LED_OFF
	led_pattern(c, c, false)
	for l in wall_lights:
		l.visible = on


## LED en alternance a / b le long des rangées (et les lampes du mur) ; flip échange les deux : le chenillard.
func led_pattern(a: Color, b: Color, flip: bool) -> void:
	if led_mm == null:
		return
	a.a = 1.0 if a != LED_OFF else 0.0
	b.a = 1.0 if b != LED_OFF else 0.0
	for i in led_mm.instance_count:
		led_mm.set_instance_color(i, a if (led_parity[i] == 1) == flip else b)
	for k in wall_lights.size():
		wall_lights[k].visible = true
		wall_lights[k].light_color = a if (k % 2 == 1) == flip else b


func _process(_delta: float) -> void:
	var cam := world.player.cam
	screen.aim(cam.global_position, -cam.global_basis.z, REACH)


func _on_money() -> void:
	if page in HOME and not counting and is_instance_valid(money_label):
		Roll.to(money_label, GameState.money, UiKit.money)


func _on_journal() -> void:
	BoardMissions.refresh(self)


func _on_items() -> void:
	if page == "status" and _watching():
		_restatus()
	elif page == "status":
		BoardStatus.refresh(self)
	elif page == "bonus":
		BoardBonus.stocks(self)


## Accueil en groupe (BoardGroup) : notre écran, à plusieurs (seul dans sa partie hébergée, rien ne change).
func _group() -> bool:
	return rival.is_empty() and Net.social()


## Disposition minimale et partagée (BoardGroup) : seulement quand on regarde la caméra d'un autre joueur.
func _watching() -> bool:
	return _group() and is_instance_valid(spectate)


## Vrai si la caméra du joueur regarde le grand écran (dot : cosinus de l'écart toléré).
func facing(min_dot: float) -> bool:
	return view_dot() > min_dot


## Cosinus entre le regard du joueur et la direction du grand écran (1 : en plein dessus).
func view_dot() -> float:
	var cam := world.player.cam
	return -cam.global_basis.z.dot((global_position - cam.global_position).normalized())


func _net_refresh() -> void:
	if page in HOME:
		_restatus()


## Page de repos : le bonus en cours en grand, sinon l'accueil (qui garde la caméra regardée : le bonus n'y est qu'un bandeau).
func _home() -> String:
	return "bonus" if _bonus() and not _watching() else "status"


func _bonus() -> bool:
	return rival.is_empty() and world.bonuses.running() and not world.bonuses.halted()


## Un bonus commence ou finit : la page de repos change ; une alerte, elle, garde l'écran.
func go_home() -> void:
	if page in HOME:
		_restatus()


## Accueil refait (groupe : membres, leurs données), mais pas sous un gain qui s'anime : la mise à jour de notre propre
## argent, publiée aussitôt, l'effaçait. Il attend sa fin (reward_done).
func _restatus() -> void:
	if is_instance_valid(reward_box):
		_stale = true
	else:
		_go(_home())


## Le gain affiché a disparu : l'accueil retardé se refait.
func reward_done() -> void:
	reward_box = null
	if (_stale or _bonus()) and page == "status":
		_go(_home())
	_stale = false


func _on_member_info(_id: int) -> void:
	_net_refresh()


## Joueur regardé changé : sa vue se bâtit (ou part), la page se refait.
func _on_watching() -> void:
	if is_instance_valid(spectate):
		spectate.queue_free()
	spectate = null
	if Net.watching:
		spectate = SpectateView.new()
		add_child(spectate)
		spectate.setup(world, self, Net.watching)
		spectate.changed.connect(_net_refresh)
	_net_refresh()


func click() -> void:
	screen.click()


func hovering() -> bool:
	return screen.hovering_clickable()


## Change de page après le signal en cours (le bouton cliqué est détruit par la reconstruction).
func _go(p: String) -> void:
	_show.call_deferred(p)


## Alerte plein écran (boss, épreuve) : texte énorme, fond et texte aux couleurs données ; sub : sous-titre, plus
## petit ; words : mots de couleurs différentes ([texte, couleur]) à la place du texte.
## rush : le fond file (BoardRush).
func show_alert(text: String, bg: Color, fg: Color, sub := "", words := [], rush := false) -> void:
	alert = {"text": text, "bg": bg, "fg": fg, "sub": sub, "words": words, "rush": rush}
	if page != "alert":
		_show("alert")
	else:
		BoardAlert.paint(self)


## Règles d'une épreuve, seules sur tout l'écran, son nom en petit (BoardRules).
func show_rules(text: String, title: String) -> void:
	rules = {"text": text, "name": title}
	_show("rules")


## Perdu avant la fin d'une épreuve commune : « ÉCHEC » au bas de l'écran, sur toutes ses pages, ou retiré.
func set_lost(on: bool) -> void:
	if lost != on:
		lost = on
		BoardLost.mark(self)
		if page == "alert":
			BoardAlert.paint(self)


## Course du dino (DinoTrial) sur tout l'écran, dessinée d'après run (BoardDino).
func show_dino(run: DinoRun) -> void:
	dino = run
	_show("dino")


## Le boss qui guette (FreezeTrial) sur tout l'écran (BoardFreeze).
func show_freeze(ev: FreezeTrial) -> void:
	freeze = ev
	_show("freeze")


## Classement d'une épreuve commune (BoardRanking), jusqu'à la fin de l'épreuve.
func show_ranking(r: TrialRanking) -> void:
	ranking = r
	_show("ranking")


## Retour à l'accueil ; reward non nul : le gain (ou la perte) s'anime à côté de l'argent (before = argent avant),
## avec sa mention (clé de traduction).
func show_status(reward := 0.0, before := 0.0, caption := "BOSS_REWARD", note := "") -> void:
	_show("status" if reward != 0.0 else _home())
	if reward != 0.0:
		BoardStatus.reward(self, reward, before, caption, note)


func _show(p: String) -> void:
	page = p
	counting = false
	_stale = false
	for c in screen.root.get_children():
		c.free()
	var pages := {"alert": BoardAlert.build, "dino": BoardDino.build, "freeze": BoardFreeze.build, "ranking": BoardRanking.build,
		"rules": BoardRules.build, "phase": BoardPhase.build, "bonus": BoardBonus.build}
	if pages.has(p):
		pages[p].call(self)
		BoardLost.mark(self)
		return
	var bg := TextureRect.new()
	bg.texture = _backdrop()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	screen.root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	screen.root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _watching():
		BoardGroup.build(self, margin)
		if _bonus():
			BoardBonus.band(self)
	else:
		BoardStatus.build(self, margin)
		if _group():
			BoardGroup.overlay(self)  # accueil habituel, plus la liste des joueurs en bas à droite
	BoardMissions.build(self, _watching())


## Fond : presque noir, un soupçon de bleu acier au centre qui se perd vers les bords (l'écran n'est pas embrumé).
static func _backdrop() -> GradientTexture2D:
	if _back == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.035, 0.045, 0.065))
		g.set_color(1, Color(0.003, 0.004, 0.007))
		_back = GradientTexture2D.new()
		_back.gradient = g
		_back.fill = GradientTexture2D.FILL_RADIAL
		_back.fill_from = Vector2(0.5, 0.42)
		_back.fill_to = Vector2(1.0, 1.15)
		_back.width = 256
		_back.height = 64
	return _back
