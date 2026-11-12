class_name Board
extends StaticBody3D
## Écran géant qui couvre presque tout le mur face à l'ascenseur, légèrement incurvé (coque : BoardFrame). Accueil
## (BoardStatus) : nom du joueur, argent (billet), stockage et inventaire, lisibles de loin. Pendant un boss,
## tout l'écran sert à l'alerte (BoardAlert) et les LED de derrière s'allument ; pendant la cinématique d'une nouvelle
## partie (Tutorial), à la vue en jeu (BoardFeed) ; pendant la course du dino (DinoEvent), au jeu (BoardDino).

const BOTTOM := 1.5  # hauteur du bas de l'écran
const MARGIN := 3.0  # espace laissé à chaque coin du mur (lit, toilettes)
const PX := 360  # hauteur de l'interface en pixels, quelle que soit la taille de l'écran
const BEZEL := 0.3  # largeur du cadre
const DEPTH := 0.3  # épaisseur de la coque
const GAP := 0.25  # écart au mur au centre, où passent les LED de derrière
const CURVE_HALF := 0.12  # demi-angle de la courbure (rad, ~7°) : très légère, quelle que soit la largeur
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
## Page d'alerte : texte, couleurs, sous-titre ; words : mots colorés un à un ([texte, couleur]) à la place du texte.
var alert := {"text": "", "bg": Color.BLACK, "fg": Color.WHITE, "sub": "", "words": []}
var feed := {"tex": null, "caption": "", "done": 0.0, "money": false, "live": false}  # vue en jeu (BoardFeed)
var dino: DinoRun  # course du dino en cours (DinoEvent), dessinée par BoardDino
var alert_label: Label
var alert_sub: Label
var alert_words: VBoxContainer
var alert_rect: ColorRect
var money_label: Label
var stocks: HBoxContainer  # blocs stockage et inventaire de l'accueil
var counting := false  # l'argent affiché est animé (récompense de boss) : on ne le remplace pas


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
		radius() - 0.003, 1.25)
	_show(page)
	if not rival.is_empty():
		set_process(false)
		screen.bake()
		return
	GameState.money_changed.connect(_on_money)
	GameState.items_changed.connect(_on_items)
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
	screen.aim(cam.global_position, -cam.global_basis.z, Player.REACH)


func _on_money() -> void:
	if page == "status" and not counting and is_instance_valid(money_label):
		money_label.text = UiKit.money(GameState.money)
	elif page == "feed":
		BoardFeed.show_money(self)


func _on_items() -> void:
	if page == "status":
		BoardStatus.refresh(self)


func click() -> void:
	screen.click()


func hovering() -> bool:
	return screen.hovering_clickable()


## Change de page après le signal en cours (le bouton cliqué est détruit par la reconstruction).
func _go(p: String) -> void:
	_show.call_deferred(p)


## Alerte plein écran (boss, événement) : texte énorme, fond et texte aux couleurs données ; sub : sous-titre, plus
## petit ; words : mots de couleurs différentes ([texte, couleur]) à la place du texte.
func show_alert(text: String, bg: Color, fg: Color, sub := "", words := []) -> void:
	alert = {"text": text, "bg": bg, "fg": fg, "sub": sub, "words": words}
	if page != "alert":
		_show("alert")
	else:
		BoardAlert.paint(self)


## Course du dino (DinoEvent) sur tout l'écran, dessinée d'après run (BoardDino).
func show_dino(run: DinoRun) -> void:
	dino = run
	_show("dino")


## Retour à l'accueil ; reward non nul : le gain (ou la perte) s'anime à côté de l'argent (before = argent avant),
## avec sa mention (clé de traduction).
func show_status(reward := 0.0, before := 0.0, caption := "BOSS_REWARD") -> void:
	_show("status")
	if reward != 0.0:
		BoardStatus.reward(self, reward, before, caption)


func _show(p: String) -> void:
	page = p
	counting = false
	for c in screen.root.get_children():
		c.free()
	if p == "alert":
		BoardAlert.build(self)
		return
	if p == "feed":
		BoardFeed.build(self)
		return
	if p == "dino":
		BoardDino.build(self)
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
	BoardStatus.build(self, margin)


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
