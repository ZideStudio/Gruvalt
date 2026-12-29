class_name BoardPhase
extends Control
## Page « phase » du grand écran (Board) : nouvelle Ascension. Le nouveau titre du joueur (« VÉTÉRAN », comme
## NetPeople.rank) entre deux colonnes de flèches vertes qui montent, comme une amélioration ; dessous, le prestige
## quand il y en a un (« PRESTIGE 13⁺⁵ », le bonus en exposant). Animé : filets verts en pixels qui s'étirent, titre
## qui claque, HOLD s en entier, puis tout s'efface sur le fond de l'accueil ; ensuite l'accueil, ou la suite
## (b.phase_info.then, qui choisit alors la page). La dernière Ascension est dite finale.
## À l'ouverture des portes au fond d'une nouvelle phase (Comeback), ou par la console (ascension). art : la même page
## en image fixe d'une carte d'information (InfoTips « phase_2_news »), toute apparue, sans grand écran.

const IN := 0.75  # apparition : filets, titre, sous-titre (s)
const HOLD := 5.0  # puis tout reste affiché, animé (s)
const CLOSE := 0.6  # effacement final (s)
const TIME := IN + HOLD + CLOSE
const UP := Color(0.45, 0.95, 0.5)  # vert de la flèche des améliorations (Icon « upgrade »)
const PX := 8  # pixel des flèches et des filets
const EDGE := 26  # filets : écart au haut et au bas de l'écran
const PUNCH := 1.6  # échelle du titre à son apparition

var b: Board  # null : image d'une carte (art)
var info := {}  # phase, prestige, bonus
var _t := 0.0
var _clock := 0.0  # boucles (flèches, titre qui respire) : elles ne s'arrêtent pas avec _t
var _still := 0  # image de carte : images rendues avant de la figer
var _lines := 0.0  # étirement des filets (0 à 1), fois l'effacement
var _title: Label
var _late: Array[Control] = []  # sous-titre et prestige, un peu après le titre
var _arrows: Array[Rising] = []


## Écran de la phase p ; prestige 0 : pas de ligne de prestige, bonus 0 : pas d'exposant ; then : après l'écran.
static func play(board: Board, p: int, prestige := 0, bonus := 0, then := Callable()) -> void:
	board.phase_info = {"p": p, "prestige": prestige, "bonus": bonus, "then": then}
	board._show("phase")
	board.world.sfx.ui("upgrade", -2.0)


static func build(board: Board) -> void:
	var page := BoardPhase.new()
	page.b = board
	page.info = board.phase_info
	board.screen.root.add_child(page)
	page._build()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = Board._backdrop()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.show_behind_parent = true
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 64)
	center.add_child(row)
	_arrows.append(_column(row, 0.0))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	row.add_child(box)
	_arrows.append(_column(row, 0.5))
	var p := int(info.get("p", GameState.phase))
	var head := tr("NET_PHASE") % p + ("" if Economy.has_phase(p + 1) else " " + tr("PHASE_FINAL"))
	var header := UiKit.title(box, head.to_upper(), 36, UiKit.DIM)
	_title = UiKit.title(box, tr("PHASE_%d" % clampi(p, 1, 3)).to_upper(), 124)
	for l in [header, _title]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_late.append(header)
	if int(info.get("prestige", 0)) > 0:
		var line := HBoxContainer.new()
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		line.add_theme_constant_override("separation", 6)
		box.add_child(line)
		UiKit.title(line, (tr("PRESTIGE_N") % int(info.prestige)).to_upper(), 52, UiKit.TEXT)
		if int(info.get("bonus", 0)) > 0:  # exposant : petit, collé en haut de la ligne
			UiKit.title(line, "+%d" % int(info.bonus), 30, UP).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_late.append(line)
	_step()


## Image fixe de l'écran de la phase p, aux proportions des images de cartes (InfoPanel.IMAGE), à la hauteur
## du grand écran.
static func art(p: int) -> Control:
	var shot := TextureRect.new()
	shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var vp := SubViewport.new()
	vp.disable_3d = true
	# Pas « quand elle est visible » : la carte se met en page transparente (InfoPanel.SETTLE), l'image se figerait vide.
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.size = Vector2i(roundi(Board.PX * InfoPanel.IMAGE.x / InfoPanel.IMAGE.y), Board.PX)
	shot.add_child(vp)
	var page := BoardPhase.new()
	page.info = {"p": p}
	page._t = IN  # tout apparu
	page._clock = 0.35  # flèches étagées
	page._still = 4
	vp.add_child(page)
	page._build()
	shot.texture = vp.get_texture()
	return shot


func _column(row: HBoxContainer, shift: float) -> Rising:
	var r := Rising.new()
	r.shift = shift
	r.custom_minimum_size = Vector2(PX * 9, PX * 34)
	row.add_child(r)
	return r


func _process(delta: float) -> void:
	if not b:  # image de carte : quelques images (mise en page posée), puis figée
		_step()
		_still -= 1
		if _still <= 0:
			set_process(false)
			(get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	_clock += delta
	_t += delta
	if _t < TIME:
		_step()
		return
	set_process(false)
	var then: Callable = b.phase_info.get("then", Callable())
	b.phase_info = {}
	# Différé : pas pendant notre propre _process, la page suivante nous libère.
	if then.is_valid():
		then.call_deferred()  # la suite choisit la page
	else:
		b.show_status.call_deferred()


func _step() -> void:
	var out := 1.0 - clampf((_t - TIME + CLOSE) / CLOSE, 0.0, 1.0)
	var x := clampf((_t - 0.15) / 0.35, 0.0, 1.0)  # le titre claque : grand et lumineux, puis à sa taille
	_title.pivot_offset = _title.size / 2
	_title.scale = Vector2.ONE * (1.0 + (PUNCH - 1.0) * pow(1.0 - x, 3.0) + 0.02 * sin(_clock * 3.0))
	_title.modulate = Color(1, 1, 1, minf(x * 3.0, 1.0) * out) * Color(1, 1, 1).lerp(Color(2.5, 2.5, 2.5), 1.0 - x)
	for c in _late:
		c.modulate.a = clampf((_t - 0.45) / 0.3, 0.0, 1.0) * out
	for r in _arrows:
		r.modulate.a = clampf((_t - 0.3) / 0.3, 0.0, 1.0) * out
		r.t = _clock
		r.queue_redraw()
	_lines = smoothstep(0.0, 0.6, _t) * out
	queue_redraw()


## Filets verts en pixels, en haut et en bas, qui s'étirent depuis le centre.
func _draw() -> void:
	var w := snappedf(size.x * minf(_lines * 1.4, 1.0) * 0.9, PX * 2)
	var c := Color(UP, minf(_lines * 3.0, 1.0))
	for y in [EDGE, size.y - EDGE - PX]:
		draw_rect(Rect2((size.x - w) / 2, y, w, PX), c)


## Colonne de flèches pleines en pixels qui montent et s'effacent en boucle, l'une après l'autre ; shift décale la
## boucle (les deux colonnes ne montent pas ensemble). Déplacement par pas d'un pixel, comme un sprite.
class Rising extends Control:
	const COUNT := 3
	const SPEED := 0.55  # tours de boucle par seconde
	var t := 0.0
	var shift := 0.0

	func _draw() -> void:
		var px := BoardPhase.PX
		var span := size.y - px * 8
		for k in COUNT:
			var u := fposmod(t * SPEED + shift + float(k) / COUNT, 1.0)
			var y := snappedf(px + span * (1.0 - u), px)
			var a := sin(PI * u)
			_arrow(Vector2(px, y + px), Color(BoardPhase.UP.darkened(0.55), a))  # ombre d'un pixel
			_arrow(Vector2(px, y), Color(BoardPhase.UP, a))

	## Flèche de 7 × 7 pixels : pointe en escalier, tige de 3.
	func _arrow(at: Vector2, c: Color) -> void:
		var px := BoardPhase.PX
		for r in 4:
			draw_rect(Rect2(at.x + (3 - r) * px, at.y + r * px, (2 * r + 1) * px, px), c)
		draw_rect(Rect2(at.x + 2 * px, at.y + 4 * px, 3 * px, 3 * px), c)
